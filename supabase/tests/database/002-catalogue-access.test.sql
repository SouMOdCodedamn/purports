-- Who may read book text (business rules BR-02 and BR-03, user story US-14).
begin;
select plan(12);

-- Fixtures, written as the database owner.
insert into auth.users (id, email) values
  ('11111111-1111-1111-1111-111111111111', 'reader@example.test'),
  ('22222222-2222-2222-2222-222222222222', 'beta@example.test'),
  ('33333333-3333-3333-3333-333333333333', 'manager@example.test');
insert into public.app_roles (user_id, role) values
  ('22222222-2222-2222-2222-222222222222', 'beta_tester'),
  ('33333333-3333-3333-3333-333333333333', 'content_manager');

insert into public.shelves (id, slug, title, sort_order) values (99, 'test-shelf', 'Test shelf', 99);
insert into public.books (id, code, title, author, kind, shelf_id, shelf_order, wave)
  values ('b0000000-0000-0000-0000-000000000001', 'tst', 'Test book', 'Test author', 'verse', 99, 1, 0);

insert into public.editions (id, book_id, source_site, permission_status, published_version) values
  ('e0000000-0000-0000-0000-000000000001', 'b0000000-0000-0000-0000-000000000001', 'granted-site', 'granted', 1),
  ('e0000000-0000-0000-0000-000000000002', 'b0000000-0000-0000-0000-000000000001', 'requested-site', 'requested', 1),
  ('e0000000-0000-0000-0000-000000000003', 'b0000000-0000-0000-0000-000000000001', 'unpublished-site', 'granted', 0);

insert into public.chapters (id, edition_id, ordinal, label) values
  ('c0000000-0000-0000-0000-000000000001', 'e0000000-0000-0000-0000-000000000001', 1, '1'),
  ('c0000000-0000-0000-0000-000000000002', 'e0000000-0000-0000-0000-000000000002', 1, '1'),
  ('c0000000-0000-0000-0000-000000000003', 'e0000000-0000-0000-0000-000000000003', 1, '1');

insert into public.passages (id, edition_id, chapter_id, canonical_ref, ordinal) values
  ('a0000000-0000-0000-0000-000000000001', 'e0000000-0000-0000-0000-000000000001', 'c0000000-0000-0000-0000-000000000001', 'tst.1.1', 1),
  ('a0000000-0000-0000-0000-000000000002', 'e0000000-0000-0000-0000-000000000002', 'c0000000-0000-0000-0000-000000000002', 'tst.1.1', 1),
  ('a0000000-0000-0000-0000-000000000003', 'e0000000-0000-0000-0000-000000000003', 'c0000000-0000-0000-0000-000000000003', 'tst.1.1', 1);

insert into public.passage_blocks (passage_id, edition_id, kind, ordinal, body, content_hash) values
  ('a0000000-0000-0000-0000-000000000001', 'e0000000-0000-0000-0000-000000000001', 'translation', 0, 'Granted text', encode(sha256('Granted text'::bytea), 'hex')),
  ('a0000000-0000-0000-0000-000000000002', 'e0000000-0000-0000-0000-000000000002', 'translation', 0, 'Requested text', encode(sha256('Requested text'::bytea), 'hex')),
  ('a0000000-0000-0000-0000-000000000003', 'e0000000-0000-0000-0000-000000000003', 'translation', 0, 'Unpublished text', encode(sha256('Unpublished text'::bytea), 'hex'));

-- A visitor who is not signed in
set local role anon;
select is(
  (select count(*)::int from public.books where code = 'tst'), 1,
  'A visitor who is not signed in can read book titles'
);
select throws_ok(
  $$ select count(*) from public.passage_blocks $$, '42501', null,
  'A visitor who is not signed in cannot read book text at all'
);
reset role;

-- An ordinary signed-in reader
set local role authenticated;
set local request.jwt.claims = '{"sub": "11111111-1111-1111-1111-111111111111", "role": "authenticated"}';
select is(
  (select count(*)::int from public.passage_blocks where edition_id = 'e0000000-0000-0000-0000-000000000001'), 1,
  'A reader can read a published edition that has permission'
);
select is(
  (select count(*)::int from public.passage_blocks where edition_id = 'e0000000-0000-0000-0000-000000000002'), 0,
  'A reader cannot read an edition without permission'
);
select is(
  (select count(*)::int from public.passages where edition_id = 'e0000000-0000-0000-0000-000000000003'), 0,
  'A reader cannot read an unpublished edition'
);
select is(
  (select count(*)::int from public.editions where book_id = 'b0000000-0000-0000-0000-000000000001'), 1,
  'A reader only sees the editions they may read'
);
select throws_ok(
  $$ insert into public.books (code, title, author, kind, shelf_id, shelf_order, wave)
     values ('zzz', 'Not allowed', 'Nobody', 'prose', 99, 2, 0) $$,
  '42501', null,
  'A reader cannot add books'
);
select throws_ok(
  $$ update public.passage_blocks set body = 'changed' $$, '42501', null,
  'A reader cannot change book text'
);
select is((select count(*)::int from public.app_roles), 0, 'A reader with no roles sees no roles');
reset role;

-- An invited beta tester
set local role authenticated;
set local request.jwt.claims = '{"sub": "22222222-2222-2222-2222-222222222222", "role": "authenticated"}';
select is(
  (select count(*)::int from public.passage_blocks
   where edition_id in ('e0000000-0000-0000-0000-000000000001', 'e0000000-0000-0000-0000-000000000002')), 2,
  'A beta tester can read published editions, with or without permission'
);
select is(
  (select count(*)::int from public.passages where edition_id = 'e0000000-0000-0000-0000-000000000003'), 0,
  'A beta tester cannot read an unpublished edition'
);
reset role;

-- A content manager checking an import
set local role authenticated;
set local request.jwt.claims = '{"sub": "33333333-3333-3333-3333-333333333333", "role": "authenticated"}';
select is(
  (select count(*)::int from public.passages where edition_id = 'e0000000-0000-0000-0000-000000000003'), 1,
  'A content manager can check an unpublished import'
);
reset role;

select * from finish();
rollback;
