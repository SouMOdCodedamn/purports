-- Security: roles, helper functions and row level security for every table.
--
-- Rules (docs/adr/0002-data-access-rule.md):
--   * Shelves and book titles are public facts: anyone may read them.
--   * Book text is licensed: only signed-in readers, and only for editions they may see (BR-02, BR-03).
--   * Reader data is private to its owner (BR-05).
--   * Nobody writes the catalogue through the API; the import worker uses the service role.

create table public.app_roles (
  user_id uuid not null references auth.users (id) on delete cascade,
  role text not null check (role in ('admin', 'content_manager', 'beta_tester')),
  granted_at timestamptz not null default now(),
  primary key (user_id, role)
);

-- Helpers live in a schema the API does not expose, so they cannot be called as endpoints.
create schema if not exists private;
grant usage on schema private to anon, authenticated;

create function private.has_role(wanted text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.app_roles r
    where r.user_id = (select auth.uid()) and r.role = wanted
  );
$$;

-- An edition is readable when it is published and permitted, or the reader is an invited
-- beta tester (published only), or a content manager or admin (everything, for checking imports).
create function private.can_read_edition(edition uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.editions e
    where e.id = edition
      and (
        (e.published_version > 0 and e.permission_status = 'granted')
        or (e.published_version > 0 and private.has_role('beta_tester'))
        or private.has_role('content_manager')
        or private.has_role('admin')
      )
  );
$$;

revoke all on function private.has_role(text) from public;
revoke all on function private.can_read_edition(uuid) from public;
grant execute on function private.has_role(text) to anon, authenticated;
grant execute on function private.can_read_edition(uuid) to anon, authenticated;

-- Turn on row level security everywhere. A table with RLS and no matching policy denies access.
alter table public.shelves enable row level security;
alter table public.books enable row level security;
alter table public.editions enable row level security;
alter table public.chapters enable row level security;
alter table public.passages enable row level security;
alter table public.passage_blocks enable row level security;
alter table public.passage_references enable row level security;
alter table public.app_roles enable row level security;
alter table public.profiles enable row level security;
alter table public.user_preferences enable row level security;
alter table public.reading_progress enable row level security;
alter table public.bookmarks enable row level security;
alter table public.highlights enable row level security;
alter table public.notes enable row level security;
alter table public.collections enable row level security;
alter table public.collection_items enable row level security;

-- Catalogue: titles are public, text needs sign-in and permission.
create policy "Anyone can read shelves" on public.shelves
  for select to anon, authenticated using (true);
create policy "Anyone can read books" on public.books
  for select to anon, authenticated using (true);
create policy "Readers see editions they may read" on public.editions
  for select to authenticated using (private.can_read_edition(id));
create policy "Readers see chapters of editions they may read" on public.chapters
  for select to authenticated using (private.can_read_edition(edition_id));
create policy "Readers see passages of editions they may read" on public.passages
  for select to authenticated using (private.can_read_edition(edition_id));
create policy "Readers see text of editions they may read" on public.passage_blocks
  for select to authenticated using (private.can_read_edition(edition_id));
create policy "Readers see references in editions they may read" on public.passage_references
  for select to authenticated using (private.can_read_edition(edition_id));

-- Roles: a user may see their own roles; only the service role grants them.
create policy "Users see their own roles" on public.app_roles
  for select to authenticated using (user_id = (select auth.uid()));

-- Profiles: the id is the user id.
create policy "Users read their own profile" on public.profiles
  for select to authenticated using (id = (select auth.uid()));
create policy "Users create their own profile" on public.profiles
  for insert to authenticated with check (id = (select auth.uid()));
create policy "Users update their own profile" on public.profiles
  for update to authenticated using (id = (select auth.uid())) with check (id = (select auth.uid()));

-- Owner-only tables: one set of four policies each.
do $$
declare
  t text;
begin
  foreach t in array array[
    'user_preferences', 'reading_progress', 'bookmarks', 'highlights',
    'notes', 'collections', 'collection_items'
  ] loop
    execute format(
      'create policy "Owner reads" on public.%I for select to authenticated using (user_id = (select auth.uid()))', t);
    execute format(
      'create policy "Owner adds" on public.%I for insert to authenticated with check (user_id = (select auth.uid()))', t);
    execute format(
      'create policy "Owner changes" on public.%I for update to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()))', t);
    execute format(
      'create policy "Owner removes" on public.%I for delete to authenticated using (user_id = (select auth.uid()))', t);
  end loop;
end;
$$;

-- Defence in depth: visitors who are not signed in get no table rights on private data at all.
revoke all on table
  public.editions, public.chapters, public.passages, public.passage_blocks,
  public.passage_references, public.app_roles, public.profiles, public.user_preferences,
  public.reading_progress, public.bookmarks, public.highlights, public.notes,
  public.collections, public.collection_items
from anon;

-- Signed-in users never write the catalogue or roles, whatever the policies say.
revoke insert, update, delete, truncate on table
  public.shelves, public.books, public.editions, public.chapters, public.passages,
  public.passage_blocks, public.passage_references, public.app_roles
from anon, authenticated;
