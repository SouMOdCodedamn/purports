-- Seed: the 6 shelves and 35 books from Plans/Book list and content import plan.md (v0.3).
-- Titles and codes only. Book text is never stored in this repository (docs/adr/0005).
-- Authors marked 'To be confirmed' need checking on each title page (content plan §4).

insert into public.shelves (id, slug, title, sort_order) values
  (1, 'start-here', 'Start here', 1),
  (2, 'questions-and-science', 'Questions and science', 2),
  (3, 'gita-and-practice', 'Gītā and practice', 3),
  (4, 'from-the-bhagavatam', 'From the Bhāgavatam', 4),
  (5, 'songs-and-prayers', 'Songs and prayers', 5),
  (6, 'deep-study', 'Deep study', 6)
on conflict (id) do update set slug = excluded.slug, title = excluded.title, sort_order = excluded.sort_order;

insert into public.books (code, title, author, kind, shelf_id, shelf_order, wave) values
  -- Shelf 1: Start here
  ('poy',  'The Perfection of Yoga', 'A.C. Bhaktivedanta Swami Prabhupāda', 'prose', 1, 1, 1),
  ('bbd',  'Beyond Birth and Death', 'A.C. Bhaktivedanta Swami Prabhupāda', 'prose', 1, 2, 1),
  ('owk',  'On the Way to Kṛṣṇa', 'A.C. Bhaktivedanta Swami Prabhupāda', 'prose', 1, 3, 1),
  ('ekc',  'Elevation to Kṛṣṇa Consciousness', 'A.C. Bhaktivedanta Swami Prabhupāda', 'prose', 1, 4, 1),
  ('rv',   'Rāja-vidyā: The King of Knowledge', 'A.C. Bhaktivedanta Swami Prabhupāda', 'prose', 1, 5, 1),
  ('ej',   'Easy Journey to Other Planets', 'A.C. Bhaktivedanta Swami Prabhupāda', 'prose', 1, 6, 1),
  ('tys',  'The Topmost Yoga System', 'A.C. Bhaktivedanta Swami Prabhupāda', 'prose', 1, 7, 1),
  ('krp',  'Kṛṣṇa, the Reservoir of Pleasure', 'A.C. Bhaktivedanta Swami Prabhupāda', 'prose', 1, 8, 1),
  ('mg',   'Kṛṣṇa Consciousness: The Matchless Gift', 'A.C. Bhaktivedanta Swami Prabhupāda', 'prose', 1, 9, 4),
  ('chk',  'On Chanting the Hare Kṛṣṇa Mantra', 'A.C. Bhaktivedanta Swami Prabhupāda', 'prose', 1, 10, 4),
  ('kcm',  'The Krishna Consciousness Movement Is Authorized', 'A.C. Bhaktivedanta Swami Prabhupāda', 'prose', 1, 11, 4),
  ('te',   'Two Essays', 'A.C. Bhaktivedanta Swami Prabhupāda', 'prose', 1, 12, 4),
  -- Shelf 2: Questions and science
  ('ssr',  'The Science of Self-Realization', 'A.C. Bhaktivedanta Swami Prabhupāda', 'prose', 2, 1, 1),
  ('pqpa', 'Perfect Questions, Perfect Answers', 'A.C. Bhaktivedanta Swami Prabhupāda', 'prose', 2, 2, 1),
  ('lcfl', 'Life Comes from Life', 'A.C. Bhaktivedanta Swami Prabhupāda', 'prose', 2, 3, 1),
  ('ds',   'Dialectic Spiritualism', 'A.C. Bhaktivedanta Swami Prabhupāda', 'prose', 2, 4, 4),
  ('sbk',  'The Scientific Basis of Kṛṣṇa Consciousness', 'To be confirmed', 'prose', 2, 5, 4),
  -- Shelf 3: Gītā and practice
  ('bg',   'Bhagavad-gītā As It Is', 'A.C. Bhaktivedanta Swami Prabhupāda', 'verse', 3, 1, 1),
  ('iso',  'Śrī Īśopaniṣad', 'A.C. Bhaktivedanta Swami Prabhupāda', 'verse', 3, 2, 1),
  ('noi',  'The Nectar of Instruction', 'A.C. Bhaktivedanta Swami Prabhupāda', 'verse', 3, 3, 1),
  ('nod',  'The Nectar of Devotion', 'A.C. Bhaktivedanta Swami Prabhupāda', 'prose', 3, 4, 2),
  ('pop',  'The Path of Perfection', 'A.C. Bhaktivedanta Swami Prabhupāda', 'prose', 3, 5, 2),
  ('tlc',  'Teachings of Lord Caitanya', 'A.C. Bhaktivedanta Swami Prabhupāda', 'prose', 3, 6, 2),
  -- Shelf 4: From the Bhāgavatam
  ('kb',   'Kṛṣṇa, the Supreme Personality of Godhead', 'A.C. Bhaktivedanta Swami Prabhupāda', 'prose', 4, 1, 2),
  ('tqk',  'Teachings of Queen Kuntī', 'A.C. Bhaktivedanta Swami Prabhupāda', 'prose', 4, 2, 2),
  ('lob',  'Light of the Bhāgavata', 'A.C. Bhaktivedanta Swami Prabhupāda', 'prose', 4, 3, 2),
  ('tlk',  'Teachings of Lord Kapila', 'A.C. Bhaktivedanta Swami Prabhupāda', 'prose', 4, 4, 4),
  ('tpm',  'Transcendental Teachings of Prahlāda Mahārāja', 'A.C. Bhaktivedanta Swami Prabhupāda', 'prose', 4, 5, 4),
  -- Shelf 5: Songs and prayers
  ('bs',   'Śrī Brahma-saṁhitā', 'To be confirmed', 'song', 5, 1, 4),
  ('mms',  'Mukunda-mālā-stotra', 'To be confirmed', 'song', 5, 2, 4),
  ('nbs',  'Nārada-bhakti-sūtra', 'To be confirmed', 'song', 5, 3, 4),
  ('sva',  'Songs of the Vaiṣṇava Ācāryas', 'To be confirmed', 'song', 5, 4, 4),
  -- Shelf 6: Deep study
  ('sb',   'Śrīmad-Bhāgavatam, Cantos 1–10 (Canto 10 as far as completed)', 'A.C. Bhaktivedanta Swami Prabhupāda', 'verse', 6, 1, 2),
  ('sbc',  'Śrīmad-Bhāgavatam, Canto 10.14 through Canto 12: Prabhupāda''s teachings', 'Compiled from the teachings of A.C. Bhaktivedanta Swami Prabhupāda', 'compilation', 6, 2, 2),
  ('cc',   'Śrī Caitanya-caritāmṛta (Ādi, Madhya, Antya)', 'A.C. Bhaktivedanta Swami Prabhupāda', 'verse', 6, 3, 2)
on conflict (code) do update set
  title = excluded.title, author = excluded.author, kind = excluded.kind,
  shelf_id = excluded.shelf_id, shelf_order = excluded.shelf_order, wave = excluded.wave;
