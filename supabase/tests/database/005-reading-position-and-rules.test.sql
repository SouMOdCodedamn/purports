-- The newest reading position wins (US-07), and the database refuses impossible values.
begin;
select plan(7);

insert into auth.users (id, email) values ('11111111-1111-1111-1111-111111111111', 'a@example.test');
insert into public.shelves (id, slug, title, sort_order) values (99, 'test-shelf', 'Test shelf', 99);
insert into public.books (id, code, title, author, kind, shelf_id, shelf_order, wave)
  values ('b0000000-0000-0000-0000-000000000001', 'tst', 'Test book', 'Test author', 'verse', 99, 1, 0);
insert into public.editions (id, book_id, source_site, permission_status, published_version)
  values ('e0000000-0000-0000-0000-000000000001', 'b0000000-0000-0000-0000-000000000001', 'granted-site', 'granted', 1);

set local role authenticated;
set local request.jwt.claims = '{"sub": "11111111-1111-1111-1111-111111111111", "role": "authenticated"}';

-- Phone saves verse 5 at 10:05; a tablet that was offline sends verse 1 from 10:01 later.
insert into public.reading_progress (user_id, edition_id, canonical_ref, client_updated_at)
  values ('11111111-1111-1111-1111-111111111111', 'e0000000-0000-0000-0000-000000000001', 'tst.1.2', '2026-12-29 10:00+05:30');
insert into public.reading_progress (user_id, edition_id, canonical_ref, client_updated_at)
  values ('11111111-1111-1111-1111-111111111111', 'e0000000-0000-0000-0000-000000000001', 'tst.1.5', '2026-12-29 10:05+05:30')
  on conflict (user_id, edition_id) do update
  set canonical_ref = excluded.canonical_ref, client_updated_at = excluded.client_updated_at;
select is(
  (select canonical_ref from public.reading_progress), 'tst.1.5',
  'A newer position replaces the older one'
);
insert into public.reading_progress (user_id, edition_id, canonical_ref, client_updated_at)
  values ('11111111-1111-1111-1111-111111111111', 'e0000000-0000-0000-0000-000000000001', 'tst.1.1', '2026-12-29 10:01+05:30')
  on conflict (user_id, edition_id) do update
  set canonical_ref = excluded.canonical_ref, client_updated_at = excluded.client_updated_at;
select is(
  (select canonical_ref from public.reading_progress), 'tst.1.5',
  'An older position arriving late does not overwrite the newer one'
);

select throws_ok(
  $$ insert into public.highlights (user_id, edition_id, canonical_ref, block_ordinal, start_offset, end_offset, quote)
     values ('11111111-1111-1111-1111-111111111111', 'e0000000-0000-0000-0000-000000000001', 'tst.1.1', 0, 5, 5, 'x') $$,
  '23514', null,
  'A highlight must cover at least one character'
);
select throws_ok(
  $$ insert into public.bookmarks (user_id, edition_id, canonical_ref)
     values ('11111111-1111-1111-1111-111111111111', 'e0000000-0000-0000-0000-000000000001', 'BG 2.47') $$,
  '23514', null,
  'A reference must use the canonical form, such as bg.2.47'
);
select throws_ok(
  $$ insert into public.user_preferences (user_id, text_scale) values ('11111111-1111-1111-1111-111111111111', 3.0) $$,
  '23514', null,
  'Text size stays within 80% to 200%'
);
select lives_ok(
  $$ insert into public.bookmarks (user_id, edition_id, canonical_ref)
     values ('11111111-1111-1111-1111-111111111111', 'e0000000-0000-0000-0000-000000000001', 'tst.1.1') $$,
  'A passage can be bookmarked'
);
select throws_ok(
  $$ insert into public.bookmarks (user_id, edition_id, canonical_ref)
     values ('11111111-1111-1111-1111-111111111111', 'e0000000-0000-0000-0000-000000000001', 'tst.1.1') $$,
  '23505', null,
  'The same passage cannot be bookmarked twice'
);
reset role;

select * from finish();
rollback;
