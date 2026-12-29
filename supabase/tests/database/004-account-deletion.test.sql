-- Deleting an account removes all of that person's data and nobody else's (FR-04, US-11).
begin;
select plan(7);

insert into auth.users (id, email) values
  ('11111111-1111-1111-1111-111111111111', 'leaving@example.test'),
  ('22222222-2222-2222-2222-222222222222', 'staying@example.test');
insert into public.shelves (id, slug, title, sort_order) values (99, 'test-shelf', 'Test shelf', 99);
insert into public.books (id, code, title, author, kind, shelf_id, shelf_order, wave)
  values ('b0000000-0000-0000-0000-000000000001', 'tst', 'Test book', 'Test author', 'verse', 99, 1, 0);
insert into public.editions (id, book_id, source_site, permission_status, published_version)
  values ('e0000000-0000-0000-0000-000000000001', 'b0000000-0000-0000-0000-000000000001', 'granted-site', 'granted', 1);

insert into public.profiles (id, display_name) values
  ('11111111-1111-1111-1111-111111111111', 'Leaving'),
  ('22222222-2222-2222-2222-222222222222', 'Staying');
insert into public.user_preferences (user_id) values
  ('11111111-1111-1111-1111-111111111111'), ('22222222-2222-2222-2222-222222222222');
insert into public.reading_progress (user_id, edition_id, canonical_ref, client_updated_at) values
  ('11111111-1111-1111-1111-111111111111', 'e0000000-0000-0000-0000-000000000001', 'tst.1.1', now()),
  ('22222222-2222-2222-2222-222222222222', 'e0000000-0000-0000-0000-000000000001', 'tst.1.1', now());
insert into public.highlights (user_id, edition_id, canonical_ref, block_ordinal, start_offset, end_offset, quote) values
  ('11111111-1111-1111-1111-111111111111', 'e0000000-0000-0000-0000-000000000001', 'tst.1.1', 0, 0, 4, 'Text'),
  ('22222222-2222-2222-2222-222222222222', 'e0000000-0000-0000-0000-000000000001', 'tst.1.1', 0, 0, 4, 'Text');
insert into public.bookmarks (user_id, edition_id, canonical_ref) values
  ('11111111-1111-1111-1111-111111111111', 'e0000000-0000-0000-0000-000000000001', 'tst.1.1');

-- What account deletion does: the auth user is removed (by the service role, later via the API).
delete from auth.users where id = '11111111-1111-1111-1111-111111111111';

select is((select count(*)::int from public.profiles where id = '11111111-1111-1111-1111-111111111111'), 0, 'The profile is gone');
select is((select count(*)::int from public.user_preferences where user_id = '11111111-1111-1111-1111-111111111111'), 0, 'The settings are gone');
select is((select count(*)::int from public.reading_progress where user_id = '11111111-1111-1111-1111-111111111111'), 0, 'The reading position is gone');
select is((select count(*)::int from public.highlights where user_id = '11111111-1111-1111-1111-111111111111'), 0, 'The highlights are gone');
select is((select count(*)::int from public.bookmarks where user_id = '11111111-1111-1111-1111-111111111111'), 0, 'The bookmarks are gone');
select is((select count(*)::int from public.highlights where user_id = '22222222-2222-2222-2222-222222222222'), 1, 'Other readers'' highlights are untouched');
select is((select count(*)::int from public.profiles), 1, 'Other readers'' profiles are untouched');

select * from finish();
rollback;
