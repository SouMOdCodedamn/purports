-- Highlights, notes, bookmarks and settings are private to their owner (BR-05).
begin;
select plan(18);

insert into auth.users (id, email) values
  ('11111111-1111-1111-1111-111111111111', 'a@example.test'),
  ('22222222-2222-2222-2222-222222222222', 'b@example.test');
insert into public.shelves (id, slug, title, sort_order) values (99, 'test-shelf', 'Test shelf', 99);
insert into public.books (id, code, title, author, kind, shelf_id, shelf_order, wave)
  values ('b0000000-0000-0000-0000-000000000001', 'tst', 'Test book', 'Test author', 'verse', 99, 1, 0);
insert into public.editions (id, book_id, source_site, permission_status, published_version)
  values ('e0000000-0000-0000-0000-000000000001', 'b0000000-0000-0000-0000-000000000001', 'granted-site', 'granted', 1);

-- Reader A saves things
set local role authenticated;
set local request.jwt.claims = '{"sub": "11111111-1111-1111-1111-111111111111", "role": "authenticated"}';
select lives_ok(
  $$ insert into public.user_preferences (user_id, theme) values ('11111111-1111-1111-1111-111111111111', 'night') $$,
  'A reader can save their settings'
);
select lives_ok(
  $$ insert into public.bookmarks (user_id, edition_id, canonical_ref)
     values ('11111111-1111-1111-1111-111111111111', 'e0000000-0000-0000-0000-000000000001', 'tst.1.1') $$,
  'A reader can bookmark a passage'
);
select lives_ok(
  $$ insert into public.highlights (id, user_id, edition_id, canonical_ref, block_ordinal, start_offset, end_offset, quote)
     values ('f0000000-0000-0000-0000-000000000001', '11111111-1111-1111-1111-111111111111',
             'e0000000-0000-0000-0000-000000000001', 'tst.1.1', 0, 0, 7, 'Granted') $$,
  'A reader can highlight text'
);
select lives_ok(
  $$ insert into public.notes (user_id, edition_id, canonical_ref, highlight_id, body)
     values ('11111111-1111-1111-1111-111111111111', 'e0000000-0000-0000-0000-000000000001', 'tst.1.1',
             'f0000000-0000-0000-0000-000000000001', 'My thought') $$,
  'A reader can add a note to their highlight'
);
select lives_ok(
  $$ insert into public.collections (id, user_id, name)
     values ('ca000000-0000-0000-0000-00000000000a', '11111111-1111-1111-1111-111111111111', 'For class') $$,
  'A reader can make a collection'
);
select lives_ok(
  $$ insert into public.collection_items (collection_id, highlight_id, user_id)
     values ('ca000000-0000-0000-0000-00000000000a', 'f0000000-0000-0000-0000-000000000001',
             '11111111-1111-1111-1111-111111111111') $$,
  'A reader can put their highlight in their collection'
);
reset role;

-- Reader B tries to see or touch A's things
set local role authenticated;
set local request.jwt.claims = '{"sub": "22222222-2222-2222-2222-222222222222", "role": "authenticated"}';
select is((select count(*)::int from public.highlights), 0, 'Another reader cannot see the highlights');
select is((select count(*)::int from public.notes), 0, 'Another reader cannot see the notes');
select is((select count(*)::int from public.bookmarks), 0, 'Another reader cannot see the bookmarks');
select is((select count(*)::int from public.user_preferences), 0, 'Another reader cannot see the settings');
update public.highlights set color = 'pink' where id = 'f0000000-0000-0000-0000-000000000001';
delete from public.notes;
select throws_ok(
  $$ insert into public.highlights (user_id, edition_id, canonical_ref, block_ordinal, start_offset, end_offset, quote)
     values ('11111111-1111-1111-1111-111111111111', 'e0000000-0000-0000-0000-000000000001', 'tst.1.1', 0, 0, 3, 'Gra') $$,
  '42501', null,
  'Another reader cannot save a highlight in someone else''s name'
);
select lives_ok(
  $$ insert into public.collections (id, user_id, name)
     values ('cb000000-0000-0000-0000-00000000000b', '22222222-2222-2222-2222-222222222222', 'Mine') $$,
  'Another reader can make their own collection'
);
select throws_ok(
  $$ insert into public.collection_items (collection_id, highlight_id, user_id)
     values ('cb000000-0000-0000-0000-00000000000b', 'f0000000-0000-0000-0000-000000000001',
             '22222222-2222-2222-2222-222222222222') $$,
  '23503', null,
  'Another reader cannot put someone else''s highlight in their collection'
);
select throws_ok(
  $$ insert into public.notes (user_id, edition_id, canonical_ref, highlight_id, body)
     values ('22222222-2222-2222-2222-222222222222', 'e0000000-0000-0000-0000-000000000001', 'tst.1.1',
             'f0000000-0000-0000-0000-000000000001', 'Not mine') $$,
  '23503', null,
  'Another reader cannot attach a note to someone else''s highlight'
);
reset role;

-- A visitor who is not signed in
set local role anon;
select throws_ok(
  $$ select count(*) from public.highlights $$, '42501', null,
  'A visitor who is not signed in cannot read any highlights'
);
reset role;

-- Nothing of A's was changed by B
select is(
  (select color from public.highlights where id = 'f0000000-0000-0000-0000-000000000001'), 'yellow',
  'The other reader''s attempt to change the highlight had no effect'
);
select is((select count(*)::int from public.notes), 1, 'The other reader''s attempt to delete the note had no effect');

-- A still sees their own highlight
set local role authenticated;
set local request.jwt.claims = '{"sub": "11111111-1111-1111-1111-111111111111", "role": "authenticated"}';
select is((select count(*)::int from public.highlights), 1, 'A reader sees their own highlight');
reset role;

select * from finish();
rollback;
