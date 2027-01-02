"""Needs a real PostgreSQL. Set TEST_DATABASE_URL to an empty, disposable database."""
import os
import time
import uuid

import jwt
import pytest

URL = os.environ.get("TEST_DATABASE_URL")
pytestmark = pytest.mark.skipif(not URL, reason="TEST_DATABASE_URL not set")

SECRET = "test-secret-that-is-long-enough-for-hs256"
os.environ.update(DATABASE_URL=URL or "", SUPABASE_JWT_SECRET=SECRET)

from fastapi import HTTPException  # noqa: E402
from fastapi.testclient import TestClient  # noqa: E402

from app import main  # noqa: E402
from migrate import migrate  # noqa: E402


@pytest.fixture(scope="module")
def client():
    migrate(URL)
    migrate(URL)  # running twice must be harmless
    return TestClient(main.app)


def auth(user, **claims):
    token = jwt.encode(
        {"sub": str(user), "aud": "authenticated", "exp": time.time() + 60, **claims},
        SECRET,
        algorithm="HS256",
    )
    return {"Authorization": f"Bearer {token}"}


def new_farm(client, headers, **extra):
    body = {"id": str(uuid.uuid4()), "name": "North", "area": "2", "crops": ["paddy"], **extra}
    return client.post("/v1/farms", json=body, headers=headers), body


def test_rejects_missing_and_bad_tokens(client):
    assert client.get("/v1/farms").status_code == 401
    assert client.get("/v1/farms", headers={"Authorization": "Bearer x"}).status_code == 401
    u = uuid.uuid4()
    assert client.get("/v1/farms", headers=auth(u, exp=time.time() - 5)).status_code == 401
    assert client.get("/v1/farms", headers=auth(u, aud="anon")).status_code == 401


def test_profile_round_trip(client):
    h = auth(uuid.uuid4())
    assert client.get("/v1/profile", headers=h).status_code == 404
    assert client.put("/v1/profile", json={"name": "  "}, headers=h).status_code == 422
    assert client.put("/v1/profile", json={"name": "Kumar"}, headers=h).status_code == 200
    assert client.get("/v1/profile", headers=h).json()["name"] == "Kumar"


def test_farm_units_retry_and_archive(client):
    h = auth(uuid.uuid4())
    res, body = new_farm(client, h, area="50", area_unit="cent")
    assert res.status_code == 201 and res.json()["area"] == 50
    assert client.post("/v1/farms", json=body, headers=h).status_code == 201
    assert len(client.get("/v1/farms", headers=h).json()["items"]) == 1
    res, _ = new_farm(client, h, area=None)
    assert res.json()["area"] is None
    assert new_farm(client, h, area="-1")[0].status_code == 422
    assert client.delete(f"/v1/farms/{body['id']}", headers=h).status_code == 204
    assert len(client.get("/v1/farms", headers=h).json()["items"]) == 1


def test_users_cannot_touch_each_other(client):
    a, b = auth(uuid.uuid4()), auth(uuid.uuid4())
    _, farm = new_farm(client, a)
    task = {"id": str(uuid.uuid4()), "farm_id": farm["id"], "title": "t", "due_date": "2027-01-01"}
    assert client.post("/v1/tasks", json=task, headers=a).status_code == 201

    assert client.get("/v1/farms", headers=b).json()["items"] == []
    assert client.get(f"/v1/tasks?farm_id={farm['id']}", headers=b).json()["items"] == []
    assert client.put(f"/v1/farms/{farm['id']}", json={"name": "x"}, headers=b).status_code == 404
    assert client.delete(f"/v1/farms/{farm['id']}", headers=b).status_code == 404
    assert client.patch(f"/v1/tasks/{task['id']}", json={"done": True}, headers=b).status_code == 404
    assert client.delete(f"/v1/tasks/{task['id']}", headers=b).status_code == 404
    other = {**task, "id": str(uuid.uuid4())}
    assert client.post("/v1/tasks", json=other, headers=b).status_code == 404
    assert client.post("/v1/farms", json=farm, headers=b).status_code == 409


def test_database_itself_isolates_users(client):
    """Even a query with no WHERE clause returns only the caller's rows."""
    new_farm(client, auth(uuid.uuid4()))
    with main.session(uuid.uuid4()) as db:
        assert db.execute("select * from farms").fetchall() == []


def test_tasks_and_export(client):
    h = auth(uuid.uuid4())
    _, farm = new_farm(client, h)
    task = {"id": str(uuid.uuid4()), "farm_id": farm["id"], "title": "Check", "due_date": "2027-01-01"}
    client.post("/v1/tasks", json=task, headers=h)
    res = client.patch(f"/v1/tasks/{task['id']}", json={"done": True, "due_date": "2027-01-03"}, headers=h)
    assert res.json()["done"] and res.json()["due_date"] == "2027-01-03"
    assert client.patch(f"/v1/tasks/{task['id']}", json={}, headers=h).status_code == 422
    data = client.get("/v1/export", headers=h).json()
    assert len(data["farms"]) == 1 and len(data["tasks"]) == 1


def test_account_deletion_is_all_or_nothing(client, monkeypatch):
    h = auth(uuid.uuid4())
    new_farm(client, h)

    def fail(_):
        raise HTTPException(502, "down")

    monkeypatch.setattr(main, "delete_auth_user", fail)
    assert client.delete("/v1/account", headers=h).status_code == 502
    assert len(client.get("/v1/farms", headers=h).json()["items"]) == 1
    monkeypatch.setattr(main, "delete_auth_user", lambda _: None)
    assert client.delete("/v1/account", headers=h).status_code == 204
    assert client.get("/v1/farms", headers=h).json()["items"] == []


def test_rate_limit(client, monkeypatch):
    monkeypatch.setattr(main, "RATE_LIMIT", 2)
    h = auth(uuid.uuid4())
    assert [client.get("/v1/farms", headers=h).status_code for _ in range(3)] == [200, 200, 429]


def test_money_records_are_exact_editable_and_private(client):
    a, b = auth(uuid.uuid4()), auth(uuid.uuid4())
    _, farm = new_farm(client, a)
    url = f"/v1/entries/{uuid.uuid4()}"
    body = {"farm_id": farm["id"], "kind": "expense", "entry_date": "2027-01-01",
            "category": "seeds", "amount": "1500.10"}
    assert client.put(url, json=body, headers=a).json()["amount"] == "1500.10"
    assert client.put(url, json={**body, "amount": "1600"}, headers=a).status_code == 200
    rows = client.get(f"/v1/entries?farm_id={farm['id']}", headers=a).json()["items"]
    assert [r["amount"] for r in rows] == ["1600.00"]

    assert client.put(url, json=body, headers=b).status_code in (404, 409)
    assert client.delete(url, headers=b).status_code == 404
    assert client.get(f"/v1/entries?farm_id={farm['id']}", headers=b).json()["items"] == []

    new = f"/v1/entries/{uuid.uuid4()}"
    sale = {**body, "kind": "sale", "amount": "100", "quantity": "2", "received": "101"}
    assert client.put(new, json=sale, headers=a).status_code == 422
    assert client.put(new, json={**body, "amount": None}, headers=a).status_code == 422
    assert client.put(new, json={**body, "amount": "1.005"}, headers=a).status_code == 422
    assert len(client.get("/v1/export", headers=a).json()["entries"]) == 1
    assert client.delete(url, headers=a).status_code == 204


def test_ai_needs_sign_in_and_sees_own_farm(client):
    body = {"messages": [{"role": "user", "content": "hi"}]}
    assert client.post("/v1/ai/chat", json=body).status_code == 401
    user = uuid.uuid4()
    new_farm(client, auth(user))
    assert "paddy" in main.farm_context(user)
    assert main.farm_context(uuid.uuid4()) == ""
