-- Farm money and harvest records.
create table farm_entries (
  id uuid primary key,
  user_id uuid not null,
  farm_id uuid not null,
  kind text not null check (kind in ('expense', 'harvest', 'sale')),
  entry_date date not null,
  crop text not null default '',
  category text not null default '',
  amount numeric(12,2) check (amount > 0),      -- expense or sale total, rupees
  received numeric(12,2) check (received >= 0), -- sale money already received
  quantity numeric(12,3) check (quantity > 0),
  unit text not null default 'kg' check (unit in ('kg', 'quintal', 'tonne', 'bag', 'piece')),
  note text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (farm_id, user_id) references farms (id, user_id) on delete cascade,
  check (kind <> 'expense' or (amount is not null and category <> '')),
  check (kind <> 'harvest' or quantity is not null),
  check (kind <> 'sale' or (amount is not null and quantity is not null
                            and coalesce(received, 0) <= amount))
);
create index farm_entries_user_idx on farm_entries (user_id, farm_id, entry_date);

alter table farm_entries enable row level security;
grant select, insert, update, delete on farm_entries to valanji_api;
create policy own_rows on farm_entries to valanji_api
  using (user_id = current_app_user()) with check (user_id = current_app_user());
