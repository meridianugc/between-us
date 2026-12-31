-- Between Us. Columns ending in _enc hold AES-256-GCM ciphertext (see src/lib/crypto.ts).
create table if not exists couples (
  id uuid primary key default gen_random_uuid(),
  created_at timestamptz not null default now()
);

create table if not exists members (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references couples(id) on delete cascade,
  slot smallint not null check (slot in (0, 1)),
  name text,
  token_hash text unique,
  joined_at timestamptz,
  unique (couple_id, slot)
);

create table if not exists moments (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references couples(id) on delete cascade,
  created_by uuid not null references members(id),
  title_enc text not null,
  created_at timestamptz not null default now(),
  -- Set when the person who started it first shares their card. Until then their partner can't see it exists.
  shared_at timestamptz,
  -- Goes up whenever a side changes, so a slow AI reply can't overwrite newer words.
  version int not null default 1,
  bridge_enc text,
  bridge_version int,
  building_since timestamptz
);
create index if not exists moments_couple on moments (couple_id, created_at desc);

create table if not exists sides (
  moment_id uuid not null references moments(id) on delete cascade,
  member_id uuid not null references members(id) on delete cascade,
  raw_enc text not null,
  card_enc text,
  approved boolean not null default false,
  support text check (support in ('relationship', 'self')),
  understood boolean not null default false,
  revision int not null default 1,
  building_since timestamptz,
  primary key (moment_id, member_id)
);

create table if not exists ai_calls (
  id bigserial primary key,
  couple_id uuid not null references couples(id) on delete cascade,
  at timestamptz not null default now()
);
create index if not exists ai_calls_recent on ai_calls (couple_id, at);
