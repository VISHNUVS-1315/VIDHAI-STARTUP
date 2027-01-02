import os
import time
from collections import defaultdict, deque
from contextlib import contextmanager
from datetime import date
from decimal import Decimal
from typing import Literal
from uuid import UUID

import httpx
import psycopg
from fastapi import Depends, FastAPI, HTTPException, Query
from psycopg.rows import dict_row
from pydantic import BaseModel, ConfigDict, Field

from . import ai
from .auth import current_user

app = FastAPI(title="Valanji API", version="0.1.0")

# 1 unit in square metres
UNITS = {
    "acre": Decimal("4046.8564224"),
    "hectare": Decimal("10000"),
    "cent": Decimal("40.468564224"),
}

# Per-process limit. Move to Redis or the proxy when running several instances.
RATE_LIMIT, WINDOW = 120, 60
_hits: dict[UUID, deque] = defaultdict(deque)


def limited_user(user: UUID = Depends(current_user)) -> UUID:
    now, q = time.monotonic(), _hits[user]
    while q and now - q[0] > WINDOW:
        q.popleft()
    if len(q) >= RATE_LIMIT:
        raise HTTPException(429, "Too many requests, try again shortly")
    q.append(now)
    return user


@contextmanager
def session(user: UUID):
    """One transaction, restricted to this user's rows by the database."""
    with psycopg.connect(os.environ["DATABASE_URL"], row_factory=dict_row) as db:
        db.execute("set local role valanji_api")
        db.execute("select set_config('app.user_id', %s, true)", [str(user)])
        db.execute("insert into users (id) values (%s) on conflict do nothing", [user])
        yield db


class In(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)


class Profile(In):
    name: str = Field(min_length=1, max_length=80)
    state: str = Field("Tamil Nadu", max_length=80)
    district: str = Field("", max_length=80)
    village: str = Field("", max_length=80)
    language: Literal["ta", "en"] = "ta"
    farming_preference: Literal["organic", "conventional", "mixed", "unsure"] = "unsure"


class Farm(In):
    name: str = Field(min_length=1, max_length=80)
    area: Decimal | None = Field(None, gt=0, le=100000, decimal_places=3)
    area_unit: Literal["acre", "hectare", "cent"] = "acre"
    location: str = Field("", max_length=200)
    soil_type: Literal["unknown", "red", "black", "alluvial", "sandy", "clay"] = "unknown"
    irrigation: Literal["unknown", "rainfed", "well", "borewell", "canal", "tank"] = "unknown"
    crops: list[str] = Field(default_factory=list, max_length=20)


class NewFarm(Farm):
    id: UUID  # chosen by the client, so a retried request cannot duplicate


class NewTask(In):
    id: UUID
    farm_id: UUID
    title: str = Field(min_length=1, max_length=200)
    due_date: date


class TaskPatch(In):
    title: str | None = Field(None, min_length=1, max_length=200)
    due_date: date | None = None
    done: bool | None = None


class Entry(In):
    farm_id: UUID
    kind: Literal["expense", "harvest", "sale"]
    entry_date: date
    crop: str = Field("", max_length=40)
    category: str = Field("", max_length=40)
    amount: Decimal | None = Field(None, gt=0, max_digits=12, decimal_places=2)
    received: Decimal | None = Field(None, ge=0, max_digits=12, decimal_places=2)
    quantity: Decimal | None = Field(None, gt=0, max_digits=12, decimal_places=3)
    unit: Literal["kg", "quintal", "tonne", "bag", "piece"] = "kg"
    note: str = Field("", max_length=200)


def entry_out(row: dict) -> dict:
    row.pop("user_id")
    for key in ("amount", "received", "quantity"):
        row[key] = None if row[key] is None else str(row[key])  # exact, not float
    return row


def farm_out(row: dict) -> dict:
    m2 = row.pop("area_m2")
    row.pop("user_id")
    row["area"] = None if m2 is None else float(round(m2 / UNITS[row["area_unit"]], 3))
    return row


def task_out(row: dict) -> dict:
    row.pop("user_id")
    return row


def farm_values(f: Farm) -> list:
    m2 = None if f.area is None else f.area * UNITS[f.area_unit]
    crops = [c.strip()[:40] for c in f.crops if c.strip()]
    return [f.name, m2, f.area_unit, f.location, f.soil_type, f.irrigation, crops]


FARM_COLS = "name, area_m2, area_unit, location, soil_type, irrigation, crops"


def farm_context(user: UUID) -> str:
    """What the assistant may know: this farmer's own district and farms."""
    with session(user) as db:
        profile = db.execute(
            "select district, farming_preference from profiles where user_id = %s", [user]
        ).fetchone()
        farms = db.execute(
            "select * from farms where user_id = %s and not archived "
            "order by created_at limit 5",
            [user],
        ).fetchall()
    lines = []
    if profile:
        lines.append(
            f"District: {profile['district']}; method: {profile['farming_preference']}"
        )
    for f in map(farm_out, farms):
        lines.append(
            f"Farm: {f['area'] or '?'} {f['area_unit']}, soil {f['soil_type']}, "
            f"water {f['irrigation']}, crops {', '.join(f['crops']) or 'none'}"
        )
    return "\n".join(lines)


app.include_router(ai.router(limited_user, farm_context))


@app.get("/health")
def health():
    return {"status": "ok"}


@app.get("/health/ready")
def ready():
    try:
        with psycopg.connect(os.environ["DATABASE_URL"], connect_timeout=3) as db:
            db.execute("select 1 from farms limit 0")
    except (KeyError, psycopg.Error):
        raise HTTPException(503, "Database not ready")
    return {"status": "ready"}


@app.get("/v1/profile")
def get_profile(user: UUID = Depends(limited_user)):
    with session(user) as db:
        row = db.execute("select * from profiles where user_id = %s", [user]).fetchone()
    if row is None:
        raise HTTPException(404, "Profile not created yet")
    row.pop("user_id")
    return row


@app.put("/v1/profile")
def put_profile(p: Profile, user: UUID = Depends(limited_user)):
    d = p.model_dump()
    cols = ", ".join(d)
    updates = ", ".join(f"{c} = excluded.{c}" for c in d)
    with session(user) as db:
        db.execute(
            f"insert into profiles (user_id, {cols}) values (%s, {', '.join(['%s'] * len(d))}) "
            f"on conflict (user_id) do update set {updates}, updated_at = now()",
            [user, *d.values()],
        )
    return d


@app.get("/v1/farms")
def list_farms(
    limit: int = Query(50, ge=1, le=100),
    offset: int = Query(0, ge=0),
    user: UUID = Depends(limited_user),
):
    with session(user) as db:
        rows = db.execute(
            "select * from farms where user_id = %s and not archived "
            "order by created_at, id limit %s offset %s",
            [user, limit, offset],
        ).fetchall()
    return {"items": [farm_out(r) for r in rows]}


@app.post("/v1/farms", status_code=201)
def create_farm(f: NewFarm, user: UUID = Depends(limited_user)):
    with session(user) as db:
        db.execute(
            f"insert into farms (id, user_id, {FARM_COLS}) "
            "values (%s,%s,%s,%s,%s,%s,%s,%s,%s) on conflict (id) do nothing",
            [f.id, user, *farm_values(f)],
        )
        row = db.execute(
            "select * from farms where id = %s and user_id = %s", [f.id, user]
        ).fetchone()
    if row is None:
        raise HTTPException(409, "That id is already in use")
    return farm_out(row)


@app.put("/v1/farms/{farm_id}")
def update_farm(farm_id: UUID, f: Farm, user: UUID = Depends(limited_user)):
    with session(user) as db:
        row = db.execute(
            f"update farms set ({FARM_COLS}, updated_at) = (%s,%s,%s,%s,%s,%s,%s, now()) "
            "where id = %s and user_id = %s and not archived returning *",
            [*farm_values(f), farm_id, user],
        ).fetchone()
    if row is None:
        raise HTTPException(404, "Farm not found")
    return farm_out(row)


@app.delete("/v1/farms/{farm_id}", status_code=204)
def archive_farm(farm_id: UUID, user: UUID = Depends(limited_user)):
    with session(user) as db:
        cur = db.execute(
            "update farms set archived = true, updated_at = now() "
            "where id = %s and user_id = %s",
            [farm_id, user],
        )
    if cur.rowcount == 0:
        raise HTTPException(404, "Farm not found")


@app.get("/v1/tasks")
def list_tasks(
    farm_id: UUID,
    limit: int = Query(200, ge=1, le=500),
    offset: int = Query(0, ge=0),
    user: UUID = Depends(limited_user),
):
    with session(user) as db:
        rows = db.execute(
            "select * from farm_tasks where user_id = %s and farm_id = %s "
            "order by done, due_date, id limit %s offset %s",
            [user, farm_id, limit, offset],
        ).fetchall()
    return {"items": [task_out(r) for r in rows]}


@app.post("/v1/tasks", status_code=201)
def create_task(t: NewTask, user: UUID = Depends(limited_user)):
    try:
        with session(user) as db:
            db.execute(
                "insert into farm_tasks (id, user_id, farm_id, title, due_date) "
                "values (%s,%s,%s,%s,%s) on conflict (id) do nothing",
                [t.id, user, t.farm_id, t.title, t.due_date],
            )
            row = db.execute(
                "select * from farm_tasks where id = %s and user_id = %s", [t.id, user]
            ).fetchone()
    except psycopg.errors.ForeignKeyViolation:
        raise HTTPException(404, "Farm not found")
    if row is None:
        raise HTTPException(409, "That id is already in use")
    return task_out(row)


@app.patch("/v1/tasks/{task_id}")
def patch_task(task_id: UUID, p: TaskPatch, user: UUID = Depends(limited_user)):
    d = p.model_dump(exclude_none=True)
    if not d:
        raise HTTPException(422, "Nothing to change")
    sets = ", ".join(f"{c} = %s" for c in d)  # keys come from TaskPatch only
    with session(user) as db:
        row = db.execute(
            f"update farm_tasks set {sets}, updated_at = now() "
            "where id = %s and user_id = %s returning *",
            [*d.values(), task_id, user],
        ).fetchone()
    if row is None:
        raise HTTPException(404, "Task not found")
    return task_out(row)


@app.delete("/v1/tasks/{task_id}", status_code=204)
def delete_task(task_id: UUID, user: UUID = Depends(limited_user)):
    with session(user) as db:
        cur = db.execute(
            "delete from farm_tasks where id = %s and user_id = %s", [task_id, user]
        )
    if cur.rowcount == 0:
        raise HTTPException(404, "Task not found")


@app.get("/v1/entries")
def list_entries(
    farm_id: UUID,
    limit: int = Query(500, ge=1, le=1000),
    offset: int = Query(0, ge=0),
    user: UUID = Depends(limited_user),
):
    with session(user) as db:
        rows = db.execute(
            "select * from farm_entries where user_id = %s and farm_id = %s "
            "order by entry_date desc, id limit %s offset %s",
            [user, farm_id, limit, offset],
        ).fetchall()
    return {"items": [entry_out(r) for r in rows]}


@app.put("/v1/entries/{entry_id}")
def save_entry(entry_id: UUID, e: Entry, user: UUID = Depends(limited_user)):
    """Create or edit. Safe to retry."""
    d = e.model_dump()
    cols = ", ".join(d)
    updates = ", ".join(f"{c} = excluded.{c}" for c in d)
    try:
        with session(user) as db:
            row = db.execute(
                f"insert into farm_entries (id, user_id, {cols}) "
                f"values (%s, %s, {', '.join(['%s'] * len(d))}) "
                f"on conflict (id) do update set {updates}, updated_at = now() "
                "where farm_entries.user_id = excluded.user_id returning *",
                [entry_id, user, *d.values()],
            ).fetchone()
    except psycopg.errors.ForeignKeyViolation:
        raise HTTPException(404, "Farm not found")
    except psycopg.errors.InsufficientPrivilege:
        raise HTTPException(409, "That id is already in use")
    except psycopg.errors.CheckViolation:
        raise HTTPException(422, "Record is incomplete or inconsistent")
    if row is None:
        raise HTTPException(409, "That id is already in use")
    return entry_out(row)


@app.delete("/v1/entries/{entry_id}", status_code=204)
def delete_entry(entry_id: UUID, user: UUID = Depends(limited_user)):
    with session(user) as db:
        cur = db.execute(
            "delete from farm_entries where id = %s and user_id = %s", [entry_id, user]
        )
    if cur.rowcount == 0:
        raise HTTPException(404, "Record not found")


@app.get("/v1/export")
def export(user: UUID = Depends(limited_user)):
    with session(user) as db:
        profile = db.execute("select * from profiles where user_id = %s", [user]).fetchone()
        farms = db.execute("select * from farms where user_id = %s", [user]).fetchall()
        tasks = db.execute("select * from farm_tasks where user_id = %s", [user]).fetchall()
        entries = db.execute("select * from farm_entries where user_id = %s", [user]).fetchall()
    return {
        "profile": profile,
        "farms": [farm_out(r) for r in farms],
        "tasks": [task_out(r) for r in tasks],
        "entries": [entry_out(r) for r in entries],
    }


def delete_auth_user(user: UUID) -> None:
    url = os.environ.get("SUPABASE_URL", "").rstrip("/")
    key = os.environ.get("SUPABASE_SERVICE_ROLE_KEY")
    if not url or not key:
        raise HTTPException(503, "Account deletion is not configured on the server")
    try:
        res = httpx.delete(
            f"{url}/auth/v1/admin/users/{user}",
            headers={"apikey": key, "Authorization": f"Bearer {key}"},
            timeout=15,
        )
    except httpx.HTTPError:
        raise HTTPException(502, "Could not reach the authentication service")
    if res.status_code not in (200, 204, 404):
        raise HTTPException(502, "Authentication service refused the deletion")


@app.delete("/v1/account", status_code=204)
def delete_account(user: UUID = Depends(limited_user)):
    with session(user) as db:
        db.execute("delete from users where id = %s", [user])
        delete_auth_user(user)  # raising here rolls the data deletion back
