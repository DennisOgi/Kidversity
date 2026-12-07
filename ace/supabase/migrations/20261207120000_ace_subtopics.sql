-- ACE subtopics, papers and question families (content load v2026.12.1).
--
-- The full content load splits each syllabus topic into subtopics, the
-- "subunits" teachers tick when they build a quiz. Questions also carry the
-- exam paper they belong to and a family id (numeric variants of one
-- authored problem share a family).
--
-- Quiz builder filter rule: a question matches when its topic is selected
-- whole, or its subtopic is selected. A topic narrowed to some subtopics
-- keeps only those; other selected topics stay whole.

CREATE TABLE public.subtopics (
  id TEXT PRIMARY KEY,
  topic_id TEXT NOT NULL REFERENCES public.topics(id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  paper_components TEXT[] NOT NULL DEFAULT '{}',
  sort_order INT NOT NULL DEFAULT 0,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX subtopics_topic_idx ON public.subtopics (topic_id, sort_order);
ALTER TABLE public.subtopics ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.subtopics FROM anon, authenticated;

ALTER TABLE public.questions
  ADD COLUMN subtopic_id TEXT REFERENCES public.subtopics(id) ON DELETE SET NULL,
  ADD COLUMN paper TEXT,
  ADD COLUMN family_id TEXT,
  ADD COLUMN variant INT;
CREATE INDEX questions_subtopic_idx ON public.questions (subtopic_id);
CREATE INDEX questions_family_idx ON public.questions (family_id);

ALTER TABLE public.lessons
  ADD COLUMN subtopic_id TEXT REFERENCES public.subtopics(id) ON DELETE SET NULL;
CREATE INDEX lessons_subtopic_idx ON public.lessons (subtopic_id);

-- Topics for the quiz builder, each with its subtopics and question counts.
CREATE OR REPLACE FUNCTION public.ace_bank_topics(p_channel TEXT)
RETURNS JSONB
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public, private
AS $$
DECLARE
  v_school UUID := private.require_staff(FALSE);
BEGIN
  PERFORM private.require_school_channel(v_school, p_channel);
  RETURN COALESCE((
    WITH usable AS (
      SELECT q.topic_id, q.subtopic_id FROM public.questions q
      WHERE q.channel_id IN (SELECT channel_id FROM private.bank_channels(p_channel))
        AND private.staff_can_use(v_school, q.school_id, q.review_status)
    )
    SELECT jsonb_agg(jsonb_build_object(
      'id', t.id, 'ref', t.syllabus_ref, 'title', t.title,
      'papers', to_jsonb(t.paper_components), 'stages', to_jsonb(t.stages),
      'prerequisite', NOT (c.stage = ANY (t.stages)),
      'questions', (SELECT count(*) FROM usable u WHERE u.topic_id = t.id),
      'subtopics', COALESCE((
        SELECT jsonb_agg(jsonb_build_object(
          'id', s.id, 'title', s.title,
          'questions', (SELECT count(*) FROM usable u WHERE u.subtopic_id = s.id)
        ) ORDER BY s.sort_order, s.id)
        FROM public.subtopics s WHERE s.topic_id = t.id
      ), '[]'::jsonb)
    ) ORDER BY NOT (c.stage = ANY (t.stages)), t.sort_order, t.id)
    FROM public.channels c
    JOIN public.topics t ON t.profile_id = c.profile_id
    WHERE c.id = p_channel
      AND (c.stage = ANY (t.stages) OR (c.as_prerequisite_links AND 'AS' = ANY (t.stages)))
  ), '[]'::jsonb);
END;
$$;

-- The bank search gains p_subtopics (and p_papers). A new parameter list is
-- a new function, so the old one is dropped first.
DROP FUNCTION public.ace_question_bank(TEXT, TEXT[], TEXT[], TEXT[], TEXT, TEXT, UUID, BOOLEAN, INT, INT);

CREATE FUNCTION public.ace_question_bank(
  p_channel TEXT,
  p_topics TEXT[] DEFAULT NULL,
  p_kinds TEXT[] DEFAULT NULL,
  p_difficulty TEXT[] DEFAULT NULL,
  p_source TEXT DEFAULT 'all',
  p_search TEXT DEFAULT NULL,
  p_class UUID DEFAULT NULL,
  p_hide_assigned BOOLEAN DEFAULT FALSE,
  p_limit INT DEFAULT 50,
  p_offset INT DEFAULT 0,
  p_subtopics TEXT[] DEFAULT NULL,
  p_papers TEXT[] DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public, private
AS $$
DECLARE
  v_school UUID := private.require_staff(FALSE);
  v_search TEXT := NULLIF(lower(btrim(COALESCE(p_search, ''))), '');
  v_any_scope BOOLEAN := p_topics IS NOT NULL OR p_subtopics IS NOT NULL;
  v_result JSONB;
BEGIN
  PERFORM private.require_school_channel(v_school, p_channel);
  IF p_class IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM public.cohorts WHERE id = p_class AND school_id = v_school
  ) THEN
    RAISE EXCEPTION 'NOT_FOUND';
  END IF;

  WITH base AS (
    SELECT q.*, t.syllabus_ref AS topic_ref, t.title AS topic_title, t.sort_order AS topic_sort,
      s.title AS subtopic_title, s.sort_order AS subtopic_sort,
      l.title AS lesson_title,
      (SELECT count(*) FROM public.assignment_items i JOIN public.assignments a ON a.id = i.assignment_id
       WHERE i.question_id = q.id AND a.school_id = v_school) AS assigned_count,
      (SELECT max(a.created_at) FROM public.assignment_items i JOIN public.assignments a ON a.id = i.assignment_id
       WHERE i.question_id = q.id AND a.school_id = v_school) AS last_assigned,
      (p_class IS NOT NULL AND EXISTS (
        SELECT 1 FROM public.assignment_items i JOIN public.assignments a ON a.id = i.assignment_id
        WHERE i.question_id = q.id AND a.cohort_id = p_class)) AS assigned_to_class
    FROM public.questions q
    LEFT JOIN public.topics t ON t.id = q.topic_id
    LEFT JOIN public.subtopics s ON s.id = q.subtopic_id
    LEFT JOIN public.lessons l ON l.id = q.lesson_id
    WHERE q.channel_id IN (SELECT channel_id FROM private.bank_channels(p_channel))
      AND private.staff_can_use(v_school, q.school_id, q.review_status)
      AND (NOT v_any_scope
           OR q.topic_id = ANY (COALESCE(p_topics, '{}'))
           OR q.subtopic_id = ANY (COALESCE(p_subtopics, '{}')))
      AND (p_kinds IS NULL OR q.kind = ANY (p_kinds))
      AND (p_difficulty IS NULL OR q.difficulty = ANY (p_difficulty))
      AND (p_papers IS NULL OR q.paper = ANY (p_papers))
      AND (COALESCE(p_source, 'all') = 'all'
           OR (p_source = 'past_paper' AND q.is_past_paper)
           OR (p_source = 'original' AND NOT q.is_past_paper))
      AND (v_search IS NULL
           OR position(v_search IN lower(q.prompt_markdown)) > 0
           OR position(v_search IN lower(q.id)) > 0
           OR position(v_search IN lower(COALESCE(t.title, ''))) > 0
           OR position(v_search IN lower(COALESCE(s.title, ''))) > 0)
  ), filtered AS (
    SELECT * FROM base
    WHERE NOT COALESCE(p_hide_assigned, FALSE)
       OR (p_class IS NOT NULL AND NOT assigned_to_class)
       OR (p_class IS NULL AND assigned_count = 0)
  ), paged AS (
    SELECT *, count(*) OVER () AS total FROM filtered
    ORDER BY topic_sort NULLS LAST, topic_ref, subtopic_sort NULLS LAST, variant NULLS FIRST, sort_order, id
    LIMIT LEAST(GREATEST(COALESCE(p_limit, 50), 1), 200)
    OFFSET GREATEST(COALESCE(p_offset, 0), 0)
  )
  SELECT jsonb_build_object(
    'total', COALESCE((SELECT max(total) FROM paged), (SELECT count(*) FROM filtered)),
    'items', COALESCE(jsonb_agg(jsonb_build_object(
      'id', p.id, 'prompt', p.prompt_markdown, 'kind', p.kind, 'max_marks', p.max_marks,
      'difficulty', p.difficulty, 'topic_id', p.topic_id, 'topic_ref', p.topic_ref,
      'topic_title', p.topic_title, 'subtopic_id', p.subtopic_id,
      'subtopic_title', p.subtopic_title, 'paper', p.paper, 'family_id', p.family_id,
      'lesson', p.lesson_title, 'stage', p.stage,
      'review_status', p.review_status, 'is_past_paper', p.is_past_paper,
      'school_private', p.school_id IS NOT NULL, 'has_parts', jsonb_array_length(p.parts) > 1,
      'assigned_count', p.assigned_count, 'last_assigned', p.last_assigned,
      'assigned_to_class', p.assigned_to_class
    ) ORDER BY p.topic_sort NULLS LAST, p.topic_ref, p.subtopic_sort NULLS LAST,
               p.variant NULLS FIRST, p.sort_order, p.id) FILTER (WHERE p.id IS NOT NULL), '[]'::jsonb)
  ) INTO v_result
  FROM paged p;
  RETURN v_result;
END;
$$;

REVOKE ALL ON FUNCTION public.ace_question_bank(TEXT, TEXT[], TEXT[], TEXT[], TEXT, TEXT, UUID, BOOLEAN, INT, INT, TEXT[], TEXT[])
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.ace_question_bank(TEXT, TEXT[], TEXT[], TEXT[], TEXT, TEXT, UUID, BOOLEAN, INT, INT, TEXT[], TEXT[])
  TO authenticated;

-- Import: subtopics, and the new question/lesson columns. Fields a package
-- does not have stay NULL, so older packages import as before.
CREATE OR REPLACE FUNCTION private.ace_import_subtopics(pkg JSONB)
RETURNS VOID
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, private
AS $$
BEGIN
  INSERT INTO public.subtopics (id, topic_id, title, paper_components, sort_order, updated_at)
  SELECT s->>'id', s->>'topic_id', s->>'title',
    ARRAY(SELECT jsonb_array_elements_text(COALESCE(s->'paper_components', '[]'::jsonb))),
    COALESCE((s->>'sort_order')::int, 0), now()
  FROM jsonb_array_elements(COALESCE(pkg->'subtopics', '[]'::jsonb)) s
  ON CONFLICT (id) DO UPDATE SET topic_id = EXCLUDED.topic_id, title = EXCLUDED.title,
    paper_components = EXCLUDED.paper_components, sort_order = EXCLUDED.sort_order,
    updated_at = now();
END;
$$;

CREATE OR REPLACE FUNCTION private.ace_import_package_v2(pkg JSONB)
RETURNS JSONB
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, private
AS $$
DECLARE
  v_result JSONB;
BEGIN
  -- Topics first (the base import), so subtopics can reference them; but
  -- lessons and questions reference subtopics, so: topics/reference data,
  -- then subtopics, then the rest.
  PERFORM private.ace_import_package(pkg || jsonb_build_object('lessons', '[]'::jsonb, 'questions', '[]'::jsonb, 'pilot_school', NULL));
  PERFORM private.ace_import_subtopics(pkg);
  v_result := private.ace_import_package(pkg);

  UPDATE public.lessons l SET subtopic_id = x->>'subtopic_id'
  FROM jsonb_array_elements(COALESCE(pkg->'lessons', '[]'::jsonb)) x
  WHERE l.id = x->>'id' AND l.school_id IS NULL
    AND l.subtopic_id IS DISTINCT FROM x->>'subtopic_id';

  UPDATE public.questions q SET subtopic_id = x->>'subtopic_id', paper = x->>'paper',
    family_id = x->>'family_id', variant = (x->>'variant')::int
  FROM jsonb_array_elements(COALESCE(pkg->'questions', '[]'::jsonb)) x
  WHERE q.id = x->>'id' AND q.school_id IS NULL;

  RETURN v_result;
END;
$$;
REVOKE ALL ON FUNCTION private.ace_import_subtopics(JSONB), private.ace_import_package_v2(JSONB)
  FROM PUBLIC, anon, authenticated;
