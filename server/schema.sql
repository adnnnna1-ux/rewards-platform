create extension if not exists pgcrypto;

create table users (
  id uuid primary key default gen_random_uuid(),
  phone text unique not null,
  device_hash text unique,
  balance_micro bigint not null default 0 check (balance_micro >= 0),
  status text not null default 'active' check (status in ('active','blocked')),
  created_at timestamptz not null default now()
);

create table refresh_tokens (
  id bigserial primary key,
  user_id uuid not null references users(id),
  token_hash text unique not null,
  expires_at timestamptz not null,
  revoked boolean not null default false
);

-- دفتر الحسابات: كل حركة تنسجل ولا تنعدل ولا تنمسح
create table ledger (
  id bigserial primary key,
  user_id uuid not null references users(id),
  amount_micro bigint not null,
  kind text not null,
  ref text not null unique,          -- يمنع احتساب نفس العملية مرتين
  balance_after bigint not null,
  meta jsonb not null default '{}',
  created_at timestamptz not null default now()
);
create index ledger_user_idx on ledger(user_id, created_at desc);
create index ledger_kind_day_idx on ledger(user_id, kind, created_at);

create function ledger_immutable() returns trigger as $$
begin raise exception 'ledger is append-only'; end $$ language plpgsql;
create trigger ledger_no_update before update or delete on ledger
  for each row execute function ledger_immutable();

create table withdrawals (
  id uuid primary key,
  user_id uuid not null references users(id),
  amount_micro bigint not null check (amount_micro > 0),
  method text not null check (method in ('asiacell','zain','zaincash','asiahawala','googleplay')),
  destination text not null,
  status text not null default 'pending' check (status in ('pending','approved','paid','rejected')),
  note text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index withdrawals_status_idx on withdrawals(status, created_at);


-- إعدادات العملة والسحب: تُدار من لوحة الإدارة.
create table if not exists app_settings (
  id integer primary key default 1 check (id = 1),
  usd_to_iqd integer not null check (usd_to_iqd between 500 and 10000),
  min_withdraw_iqd integer not null default 10000 check (min_withdraw_iqd >= 10000),
  updated_at timestamptz not null default now()
);
insert into app_settings(id, usd_to_iqd, min_withdraw_iqd)
values (1, 1300, 10000) on conflict (id) do nothing;

-- Play Integrity: nonce يصدره الخادم ويُستخدم مرة واحدة.
create table if not exists integrity_nonces (
  nonce_hash text primary key,
  device_hash text not null,
  expires_at timestamptz not null
);

-- المهام المباشرة: يدفع ثمنها المعلن، ويُضاف الرصيد بعد مراجعة الإثبات.
create table if not exists direct_tasks (
  id uuid primary key,
  title text not null,
  url text not null,
  price_iqd integer not null check (price_iqd > 0),
  max_completions integer not null check (max_completions > 0),
  active boolean not null default true,
  created_at timestamptz not null default now()
);
create table if not exists task_submissions (
  id uuid primary key,
  task_id uuid not null references direct_tasks(id),
  user_id uuid not null references users(id),
  proof text not null,
  status text not null default 'pending' check (status in ('pending','approved','rejected')),
  created_at timestamptz not null default now(),
  unique (task_id, user_id)
);

-- تسجيل الدخول بحساب Google: المستخدم قد لا يملك رقم هاتف.
alter table users alter column phone drop not null;
alter table users add column if not exists email text unique;
