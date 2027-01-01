-- The API runs every request as valanji_api so row level security always applies.
do $$ begin
  if not exists (select 1 from pg_roles where rolname = 'valanji_api') then
    create role valanji_api nologin;
  end if;
  execute format('grant valanji_api to %I', current_user);
end $$;

create table users (
  id uuid primary key,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table profiles (
  user_id uuid primary key references users on delete cascade,
  name text not null check (length(trim(name)) between 1 and 80),
  state text not null default 'Tamil Nadu',
  district text not null default '',
  village text not null default '',
  language text not null default 'ta' check (language in ('ta', 'en')),
  farming_preference text not null default 'unsure'
    check (farming_preference in ('organic', 'conventional', 'mixed', 'unsure')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table farms (
  id uuid primary key,
  user_id uuid not null references users on delete cascade,
  name text not null check (length(trim(name)) between 1 and 80),
  area_m2 numeric(16,4) check (area_m2 > 0),
  area_unit text not null default 'acre' check (area_unit in ('acre', 'hectare', 'cent')),
  location text not null default '',
  soil_type text not null default 'unknown'
    check (soil_type in ('unknown', 'red', 'black', 'alluvial', 'sandy', 'clay')),
  irrigation text not null default 'unknown'
    check (irrigation in ('unknown', 'rainfed', 'well', 'borewell', 'canal', 'tank')),
  crops text[] not null default '{}',
  archived boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (id, user_id)
);
create index farms_user_idx on farms (user_id, created_at);

create table farm_tasks (
  id uuid primary key,
  user_id uuid not null,
  farm_id uuid not null,
  title text not null check (length(trim(title)) between 1 and 200),
  due_date date not null,
  done boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (farm_id, user_id) references farms (id, user_id) on delete cascade
);
create index farm_tasks_user_due_idx on farm_tasks (user_id, due_date);

create function current_app_user() returns uuid language sql stable as
  $$ select nullif(current_setting('app.user_id', true), '')::uuid $$;

do $$ declare t text; begin
  foreach t in array array['users','profiles','farms','farm_tasks'] loop
    execute format('alter table %I enable row level security', t);
    execute format('grant select, insert, update, delete on %I to valanji_api', t);
    execute format(
      'create policy own_rows on %I to valanji_api using (%2$s = current_app_user()) with check (%2$s = current_app_user())',
      t, case t when 'users' then 'id' else 'user_id' end);
  end loop;
end $$;

grant usage on schema public to valanji_api;
