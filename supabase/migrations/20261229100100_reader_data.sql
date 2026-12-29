-- Reader data: profiles, preferences, reading position, bookmarks, highlights, notes, collections.
--
-- Every row belongs to one signed-in user and is private to them (business rule BR-05).
-- Rows that sync from phones use client-made UUIDs, so a retry never makes a duplicate,
-- and deleted_at instead of a hard delete, so other devices learn about the deletion.
-- Deleting the user in auth.users removes all of their rows (account deletion, FR-04).

create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  display_name text check (length(display_name) between 1 and 80),
  reader_type text check (reader_type in ('new', 'daily', 'deep', 'listener')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.user_preferences (
  user_id uuid primary key references auth.users (id) on delete cascade,
  theme text not null default 'paper' check (theme in ('paper', 'sepia', 'night')),
  typeface text not null default 'serif' check (typeface in ('serif', 'sans', 'legible')),
  text_scale numeric(3, 2) not null default 1.00 check (text_scale between 0.80 and 2.00),
  line_spacing text not null default 'comfort' check (line_spacing in ('tight', 'comfort', 'airy')),
  wifi_only_downloads boolean not null default true,
  updated_at timestamptz not null default now()
);

create table public.reading_progress (
  user_id uuid not null references auth.users (id) on delete cascade,
  edition_id uuid not null references public.editions (id) on delete cascade,
  canonical_ref text not null check (canonical_ref ~ '^[a-z]{2,6}(\.[0-9a-z]+(-[0-9]+)?)+$'),
  block_ordinal integer not null default 0 check (block_ordinal >= 0),
  client_updated_at timestamptz not null,
  updated_at timestamptz not null default now(),
  primary key (user_id, edition_id)
);

comment on column public.reading_progress.client_updated_at is 'When the reader moved, by the device clock. The newest position wins (US-07).';

create table public.bookmarks (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  edition_id uuid not null references public.editions (id) on delete cascade,
  canonical_ref text not null check (canonical_ref ~ '^[a-z]{2,6}(\.[0-9a-z]+(-[0-9]+)?)+$'),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

create unique index bookmarks_one_per_passage
  on public.bookmarks (user_id, edition_id, canonical_ref) where deleted_at is null;

create index bookmarks_sync_idx on public.bookmarks (user_id, updated_at);

create table public.highlights (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  edition_id uuid not null references public.editions (id) on delete cascade,
  canonical_ref text not null check (canonical_ref ~ '^[a-z]{2,6}(\.[0-9a-z]+(-[0-9]+)?)+$'),
  block_id uuid references public.passage_blocks (id) on delete set null,
  block_ordinal integer not null check (block_ordinal >= 0),
  start_offset integer not null check (start_offset >= 0),
  end_offset integer not null,
  quote text not null check (length(quote) between 1 and 2000),
  block_hash text check (block_hash ~ '^[0-9a-f]{64}$'),
  color text not null default 'yellow' check (color in ('yellow', 'green', 'blue', 'pink')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  check (end_offset > start_offset),
  -- lets notes and collection items prove the highlight belongs to the same user
  unique (id, user_id)
);

comment on column public.highlights.block_id is 'Set to null if a re-import replaces the block; canonical_ref, block_ordinal, quote and block_hash are kept so the highlight can be re-anchored.';

create index highlights_sync_idx on public.highlights (user_id, updated_at);

create table public.notes (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  edition_id uuid not null references public.editions (id) on delete cascade,
  canonical_ref text not null check (canonical_ref ~ '^[a-z]{2,6}(\.[0-9a-z]+(-[0-9]+)?)+$'),
  highlight_id uuid,
  body text not null check (length(body) between 1 and 10000),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  foreign key (highlight_id, user_id) references public.highlights (id, user_id) on delete cascade
);

create index notes_sync_idx on public.notes (user_id, updated_at);

create table public.collections (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  name text not null check (length(name) between 1 and 80),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (id, user_id)
);

create table public.collection_items (
  collection_id uuid not null,
  highlight_id uuid not null,
  user_id uuid not null references auth.users (id) on delete cascade,
  added_at timestamptz not null default now(),
  primary key (collection_id, highlight_id),
  -- both sides must belong to the same user, even if a policy were ever wrong
  foreign key (collection_id, user_id) references public.collections (id, user_id) on delete cascade,
  foreign key (highlight_id, user_id) references public.highlights (id, user_id) on delete cascade
);

-- Newest reading position wins: an update carrying an older device time is ignored.
create function public.keep_newest_reading_position()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.client_updated_at <= old.client_updated_at then
    return old;
  end if;
  new.updated_at := now();
  return new;
end;
$$;

create trigger reading_progress_keep_newest before update on public.reading_progress
  for each row execute function public.keep_newest_reading_position();

create trigger profiles_set_updated_at before update on public.profiles
  for each row execute function public.set_updated_at();
create trigger user_preferences_set_updated_at before update on public.user_preferences
  for each row execute function public.set_updated_at();
create trigger bookmarks_set_updated_at before update on public.bookmarks
  for each row execute function public.set_updated_at();
create trigger highlights_set_updated_at before update on public.highlights
  for each row execute function public.set_updated_at();
create trigger notes_set_updated_at before update on public.notes
  for each row execute function public.set_updated_at();
create trigger collections_set_updated_at before update on public.collections
  for each row execute function public.set_updated_at();
