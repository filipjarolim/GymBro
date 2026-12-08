import type postgres from "postgres";

const statements = [
  `create extension if not exists pgcrypto`,
  `create table if not exists users (
    id uuid primary key default gen_random_uuid(),
    google_sub text not null unique,
    email text,
    display_name text not null,
    avatar_url text,
    is_trainer boolean not null default false,
    created_at timestamptz not null default now()
  )`,
  `create table if not exists trainer_invites (
    code text primary key,
    trainer_id uuid not null references users (id) on delete cascade,
    expires_at timestamptz not null,
    redeemed_by uuid references users (id),
    created_at timestamptz not null default now()
  )`,
  `create table if not exists trainer_clients (
    id uuid primary key default gen_random_uuid(),
    trainer_id uuid not null references users (id) on delete cascade,
    client_id uuid not null references users (id) on delete cascade,
    created_at timestamptz not null default now(),
    unique (trainer_id, client_id),
    check (trainer_id <> client_id)
  )`,
  `create index if not exists trainer_clients_client_idx on trainer_clients (client_id)`,
  `create index if not exists trainer_invites_open_idx on trainer_invites (trainer_id, created_at desc) where redeemed_by is null`,
  `create table if not exists activity_shares (
    id uuid primary key default gen_random_uuid(),
    owner_id uuid not null references users (id) on delete cascade,
    recipient_id uuid not null references users (id) on delete cascade,
    local_activity_id text not null,
    kind text not null,
    title text not null,
    summary text not null,
    performed_at timestamptz not null,
    created_at timestamptz not null default now(),
    unique (owner_id, recipient_id, local_activity_id)
  )`,
  `create index if not exists activity_shares_recipient_idx on activity_shares (recipient_id, performed_at desc)`,
  `create index if not exists activity_shares_owner_idx on activity_shares (owner_id, performed_at desc)`,
  `create table if not exists conversations (
    id uuid primary key default gen_random_uuid(),
    unique_pair text not null unique,
    created_at timestamptz not null default now()
  )`,
  `create table if not exists conversation_members (
    conversation_id uuid not null references conversations (id) on delete cascade,
    user_id uuid not null references users (id) on delete cascade,
    primary key (conversation_id, user_id)
  )`,
  `create index if not exists conversation_members_user_idx on conversation_members (user_id)`,
  `create table if not exists messages (
    id uuid primary key default gen_random_uuid(),
    conversation_id uuid not null references conversations (id) on delete cascade,
    sender_id uuid not null references users (id) on delete cascade,
    body text not null,
    created_at timestamptz not null default now(),
    check (char_length(body) between 1 and 2000)
  )`,
  `create index if not exists messages_conversation_idx on messages (conversation_id, created_at)`,
  `do $$
  declare
    t text;
  begin
    foreach t in array array[
      'users',
      'trainer_invites',
      'trainer_clients',
      'activity_shares',
      'conversations',
      'conversation_members',
      'messages'
    ]
    loop
      execute format('alter table %I enable row level security', t);
      if exists (select 1 from pg_roles where rolname = 'anon') then
        execute format('revoke all on table %I from anon', t);
      end if;
      if exists (select 1 from pg_roles where rolname = 'authenticated') then
        execute format('revoke all on table %I from authenticated', t);
      end if;
    end loop;
  end $$`,
];

/** Additive freemium tables — always applied (safe on existing DBs). */
const monetizationStatements = [
  `create table if not exists subscriptions (
    id uuid primary key default gen_random_uuid(),
    user_id uuid not null references users (id) on delete cascade,
    store text not null default 'apple',
    product_id text not null,
    original_transaction_id text not null,
    status text not null,
    expires_at timestamptz,
    raw_payload jsonb,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now(),
    unique (store, original_transaction_id)
  )`,
  `create index if not exists subscriptions_user_idx on subscriptions (user_id, expires_at desc)`,
  `create table if not exists entitlement_overrides (
    id uuid primary key default gen_random_uuid(),
    user_id uuid not null references users (id) on delete cascade,
    entitlement_id text not null,
    expires_at timestamptz,
    note text,
    created_at timestamptz not null default now(),
    unique (user_id, entitlement_id)
  )`,
  `create index if not exists entitlement_overrides_user_idx on entitlement_overrides (user_id)`,
  `do $$
  declare
    t text;
  begin
    foreach t in array array['subscriptions', 'entitlement_overrides']
    loop
      execute format('alter table %I enable row level security', t);
      if exists (select 1 from pg_roles where rolname = 'anon') then
        execute format('revoke all on table %I from anon', t);
      end if;
      if exists (select 1 from pg_roles where rolname = 'authenticated') then
        execute format('revoke all on table %I from authenticated', t);
      end if;
    end loop;
  end $$`,
];

export async function ensureSchema(sql: ReturnType<typeof postgres>): Promise<void> {
  const [ready] = await sql<{ ready: boolean }[]>`
    select (
      to_regclass('public.users') is not null
      and to_regclass('public.conversation_members_user_idx') is not null
      and to_regclass('public.activity_shares_owner_idx') is not null
      and to_regclass('public.trainer_invites_open_idx') is not null
    ) as ready
  `;
  if (!ready?.ready) {
    for (const statement of statements) {
      await sql.unsafe(statement);
    }
  }
  for (const statement of monetizationStatements) {
    await sql.unsafe(statement);
  }
}
