-- Guards that protect every future migration, not just today's tables.
begin;
select plan(6);

select is_empty(
  $$ select tablename::text from pg_tables where schemaname = 'public' and not rowsecurity $$,
  'Every table in public has row level security turned on'
);

select is_empty(
  $$ select c.relname::text
     from pg_class c join pg_namespace n on n.oid = c.relnamespace
     where n.nspname = 'public' and c.relkind = 'r'
       and not exists (select 1 from pg_policy p where p.polrelid = c.oid) $$,
  'Every table in public has at least one policy, so its access rules are written down'
);

select is_empty(
  $$ select p.proname::text
     from pg_proc p join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public' and p.prosecdef $$,
  'No security definer function sits in the public schema, where the API could call it'
);

select is_empty(
  $$ select p.proname::text
     from pg_proc p join pg_namespace n on n.oid = p.pronamespace
     where n.nspname in ('public', 'private') and p.prosecdef
       and not exists (
         select 1 from unnest(coalesce(p.proconfig, '{}')) setting where setting like 'search_path=%'
       ) $$,
  'Every security definer function pins its search_path'
);

select is((select count(*)::int from public.shelves), 6, 'The seed has 6 shelves');
select is((select count(*)::int from public.books), 35, 'The seed has 35 books');

select * from finish();
rollback;
