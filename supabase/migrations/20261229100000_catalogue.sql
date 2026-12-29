-- Catalogue: shelves, books, editions, chapters, passages, passage blocks and references.
--
-- Only the import worker (service role) writes these tables. Readers get read access
-- through row level security, set up in 20261229100200_security.sql.
-- Design: docs/adr/0003-passage-content-model.md

create type public.book_kind as enum ('verse', 'prose', 'song', 'compilation');

create type public.permission_status as enum ('not_requested', 'requested', 'granted', 'refused');

create type public.block_kind as enum (
  'devanagari', 'bengali', 'transliteration', 'synonyms', 'translation', 'purport',
  'heading', 'paragraph', 'verse_quote', 'source'
);

-- Keeps updated_at honest: the database sets it, not the client.
create function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

create table public.shelves (
  id smallint primary key,
  slug text not null unique check (slug ~ '^[a-z][a-z0-9-]{1,40}$'),
  title text not null check (length(title) between 1 and 80),
  sort_order smallint not null unique
);

create table public.books (
  id uuid primary key default gen_random_uuid(),
  code text not null unique check (code ~ '^[a-z]{2,6}$'),
  title text not null check (length(title) between 1 and 200),
  author text not null check (length(author) between 1 and 200),
  kind public.book_kind not null,
  shelf_id smallint not null references public.shelves (id),
  shelf_order smallint not null check (shelf_order > 0),
  wave smallint not null check (wave between 0 and 4),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (shelf_id, shelf_order)
);

comment on column public.books.code is 'Permanent book code, the first part of every canonical_ref (for example bg in bg.2.47). Never reused or changed.';

create table public.editions (
  id uuid primary key default gen_random_uuid(),
  book_id uuid not null references public.books (id) on delete cascade,
  language text not null default 'en' check (language ~ '^[a-z]{2,3}$'),
  edition_year smallint check (edition_year between 1900 and 2100),
  source_site text not null check (length(source_site) between 1 and 100),
  source_code text,
  source_url text,
  permission_status public.permission_status not null default 'not_requested',
  published_version integer not null default 0 check (published_version >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (book_id, language, source_site)
);

comment on column public.editions.published_version is '0 means never published. Readers only see an edition once it is published.';
comment on column public.editions.permission_status is 'Business rule BR-02: only granted editions are shown beyond invited beta testers.';

create table public.chapters (
  id uuid primary key default gen_random_uuid(),
  edition_id uuid not null references public.editions (id) on delete cascade,
  parent_id uuid,
  ordinal integer not null check (ordinal >= 0),
  label text not null check (length(label) between 1 and 40),
  title text,
  -- lets passages and child chapters prove they belong to the same edition
  unique (id, edition_id),
  unique nulls not distinct (edition_id, parent_id, ordinal),
  foreign key (parent_id, edition_id) references public.chapters (id, edition_id) on delete cascade
);

comment on column public.chapters.parent_id is 'Cantos and līlās sit above chapters (Śrīmad-Bhāgavatam, Caitanya-caritāmṛta).';

create table public.passages (
  id uuid primary key default gen_random_uuid(),
  edition_id uuid not null references public.editions (id) on delete cascade,
  chapter_id uuid not null,
  canonical_ref text not null check (canonical_ref ~ '^[a-z]{2,6}(\.[0-9a-z]+(-[0-9]+)?)+$'),
  ordinal integer not null check (ordinal >= 0),
  verse_start integer check (verse_start > 0),
  verse_end integer,
  target_ref text check (target_ref ~ '^[a-z]{2,6}(\.[0-9a-z]+(-[0-9]+)?)+$'),
  source_label text check (length(source_label) between 1 and 300),
  source_ref text check (source_ref ~ '^[a-z]{2,6}(\.[0-9a-z]+(-[0-9]+)?)+$'),
  check (verse_end is null or (verse_start is not null and verse_end >= verse_start)),
  unique (id, edition_id),
  unique (edition_id, canonical_ref),
  unique (chapter_id, ordinal),
  foreign key (chapter_id, edition_id) references public.chapters (id, edition_id) on delete cascade
);

comment on column public.passages.canonical_ref is 'Stable address of a passage, the same across editions and languages (bg.2.47, sb.7.14.3-4, sbc.10.14.3.1).';
comment on column public.passages.target_ref is 'Compilations only: the verse this entry explains (sb.10.14.3).';

create index passages_target_ref_idx on public.passages (target_ref) where target_ref is not null;

create table public.passage_blocks (
  id uuid primary key default gen_random_uuid(),
  passage_id uuid not null,
  edition_id uuid not null references public.editions (id) on delete cascade,
  kind public.block_kind not null,
  ordinal integer not null check (ordinal >= 0),
  body text not null check (length(body) > 0),
  content_hash text not null check (content_hash ~ '^[0-9a-f]{64}$'),
  unique (passage_id, ordinal),
  foreign key (passage_id, edition_id) references public.passages (id, edition_id) on delete cascade
);

comment on column public.passage_blocks.content_hash is 'SHA-256 of body. Used to re-anchor highlights when an edition is corrected.';

create index passage_blocks_edition_idx on public.passage_blocks (edition_id);

create table public.passage_references (
  target_ref text not null check (target_ref ~ '^[a-z]{2,6}(\.[0-9a-z]+(-[0-9]+)?)+$'),
  passage_id uuid not null,
  edition_id uuid not null references public.editions (id) on delete cascade,
  relation text not null check (relation in ('quotes', 'explains')),
  primary key (target_ref, passage_id, relation),
  foreign key (passage_id, edition_id) references public.passages (id, edition_id) on delete cascade
);

comment on table public.passage_references is 'Powers "Where he quotes this verse" (quotes) and "Prabhupāda on this verse" (explains).';

create index passage_references_edition_idx on public.passage_references (edition_id);

create trigger books_set_updated_at before update on public.books
  for each row execute function public.set_updated_at();

create trigger editions_set_updated_at before update on public.editions
  for each row execute function public.set_updated_at();
