-- ACE quizzes and assignments (phase 4, first slice).
--
-- Teachers build a quiz from the question bank, filtered to the syllabus
-- topics their class has covered, then assign it to a class or to named
-- students with an opening time, a due time, an optional time limit, a
-- calculator setting and a results-release rule. Students see the task on
-- their home page and sit it once; the server keeps the clock.
--
-- Rules carried over from the rest of ACE:
-- * Answer keys never reach a learner before their results are released.
-- * A correct final answer never earns method marks automatically: numeric
--   and written questions go to the teacher's marking queue. Multiple choice
--   has no method, so a matching option earns the question's marks.
-- * Everything is scoped to the caller's school.
--
-- Time limits and due times are enforced on the server. Sittings that ran
-- out of time are submitted with their last saved answers the next time
-- anyone in the school opens a task list, an assignment or the marking queue.

-- Tables ------------------------------------------------------------------------

-- Topics a class has covered; the quiz builder starts from these.
CREATE TABLE public.cohort_topics (
  cohort_id UUID NOT NULL REFERENCES public.cohorts(id) ON DELETE CASCADE,
  topic_id TEXT NOT NULL REFERENCES public.topics(id) ON DELETE CASCADE,
  marked_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (cohort_id, topic_id)
);
CREATE INDEX cohort_topics_topic_idx ON public.cohort_topics (topic_id);
CREATE INDEX cohort_topics_marked_by_idx ON public.cohort_topics (marked_by);

CREATE TABLE public.quizzes (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  school_id UUID NOT NULL REFERENCES public.schools(id) ON DELETE CASCADE,
  channel_id TEXT NOT NULL REFERENCES public.channels(id),
  title TEXT NOT NULL CHECK (char_length(btrim(title)) BETWEEN 1 AND 120),
  instructions TEXT CHECK (instructions IS NULL OR char_length(instructions) <= 2000),
  created_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  archived_at TIMESTAMPTZ
);
CREATE INDEX quizzes_school_idx ON public.quizzes (school_id, updated_at DESC);
CREATE INDEX quizzes_channel_idx ON public.quizzes (channel_id);
CREATE INDEX quizzes_created_by_idx ON public.quizzes (created_by);

CREATE TABLE public.quiz_items (
  quiz_id UUID NOT NULL REFERENCES public.quizzes(id) ON DELETE CASCADE,
  question_id TEXT NOT NULL REFERENCES public.questions(id) ON DELETE CASCADE,
  position INT NOT NULL,
  PRIMARY KEY (quiz_id, question_id)
);
CREATE INDEX quiz_items_question_idx ON public.quiz_items (question_id);

CREATE TABLE public.assignments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  school_id UUID NOT NULL REFERENCES public.schools(id) ON DELETE CASCADE,
  quiz_id UUID REFERENCES public.quizzes(id) ON DELETE SET NULL,
  channel_id TEXT NOT NULL REFERENCES public.channels(id),
  title TEXT NOT NULL CHECK (char_length(btrim(title)) BETWEEN 1 AND 120),
  instructions TEXT CHECK (instructions IS NULL OR char_length(instructions) <= 2000),
  cohort_id UUID REFERENCES public.cohorts(id) ON DELETE SET NULL,
  opens_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  due_at TIMESTAMPTZ,
  time_limit_minutes INT CHECK (time_limit_minutes IS NULL OR time_limit_minutes BETWEEN 1 AND 600),
  -- Accept work after the due time (marked late) instead of closing.
  allow_late BOOLEAN NOT NULL DEFAULT FALSE,
  allow_calculator BOOLEAN NOT NULL DEFAULT TRUE,
  shuffle_questions BOOLEAN NOT NULL DEFAULT FALSE,
  -- When students see marks, answers and worked solutions.
  results_release TEXT NOT NULL DEFAULT 'after_submit'
    CHECK (results_release IN ('after_submit', 'after_due', 'manual')),
  released_at TIMESTAMPTZ,
  closed_at TIMESTAMPTZ,
  created_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CHECK (due_at IS NULL OR due_at > opens_at),
  CHECK (results_release <> 'after_due' OR due_at IS NOT NULL)
);
CREATE INDEX assignments_school_idx ON public.assignments (school_id, created_at DESC);
CREATE INDEX assignments_quiz_idx ON public.assignments (quiz_id);
CREATE INDEX assignments_cohort_idx ON public.assignments (cohort_id);
CREATE INDEX assignments_channel_idx ON public.assignments (channel_id);
CREATE INDEX assignments_created_by_idx ON public.assignments (created_by);

-- The questions as they were when the quiz was assigned.
CREATE TABLE public.assignment_items (
  assignment_id UUID NOT NULL REFERENCES public.assignments(id) ON DELETE CASCADE,
  question_id TEXT NOT NULL REFERENCES public.questions(id),
  question_version INT NOT NULL,
  position INT NOT NULL,
  max_marks INT NOT NULL CHECK (max_marks >= 0),
  PRIMARY KEY (assignment_id, question_id)
);
CREATE INDEX assignment_items_question_idx ON public.assignment_items (question_id);

-- One row per student the work is set for: their sitting and saved answers.
CREATE TABLE public.assignment_students (
  assignment_id UUID NOT NULL REFERENCES public.assignments(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  started_at TIMESTAMPTZ,
  -- Fixed when the student starts: the earliest of the time limit, the due
  -- time (unless late work is allowed) and the close time. Null = no limit.
  deadline_at TIMESTAMPTZ,
  -- Autosaved answers keyed by question id, e.g.
  -- {"q1": {"final_answer": 12, "unit": "m", "working_text": "..."}, "q2": {"option": "B"}}
  answers JSONB NOT NULL DEFAULT '{}'::jsonb,
  saved_at TIMESTAMPTZ,
  submitted_at TIMESTAMPTZ,
  submit_reason TEXT CHECK (submit_reason IN ('student', 'time_up', 'closed')),
  late BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (assignment_id, user_id)
);
CREATE INDEX assignment_students_user_idx ON public.assignment_students (user_id);
CREATE INDEX assignment_students_open_sittings_idx ON public.assignment_students (deadline_at)
  WHERE submitted_at IS NULL AND started_at IS NOT NULL;

ALTER TABLE public.attempts
  ADD COLUMN assignment_id UUID REFERENCES public.assignments(id) ON DELETE SET NULL;
CREATE UNIQUE INDEX attempts_assignment_question_uidx
  ON public.attempts (assignment_id, user_id, question_id)
  WHERE assignment_id IS NOT NULL;

ALTER TABLE public.cohort_topics ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.quizzes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.quiz_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.assignments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.assignment_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.assignment_students ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.cohort_topics, public.quizzes, public.quiz_items, public.assignments,
  public.assignment_items, public.assignment_students FROM PUBLIC, anon, authenticated;
-- No policies: every read and write goes through the functions below.

-- Helpers ------------------------------------------------------------------------

-- Channels whose questions a quiz in p_channel may use: the channel itself
-- and, for A2 channels, the AS channel of the same syllabus (prerequisites).
CREATE OR REPLACE FUNCTION private.bank_channels(p_channel TEXT)
RETURNS TABLE (channel_id TEXT)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, private
AS $$
  SELECT p_channel
  UNION
  SELECT c2.id FROM public.channels c
  JOIN public.channels c2 ON c2.profile_id = c.profile_id AND c2.stage = 'AS'
  WHERE c.id = p_channel AND c.as_prerequisite_links;
$$;

-- May staff of p_school put this question in front of their students?
CREATE OR REPLACE FUNCTION private.staff_can_use(p_school UUID, p_q_school UUID, p_review TEXT)
RETURNS BOOLEAN
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, private
AS $$
  SELECT p_review <> 'archived'
    AND (p_q_school IS NULL OR p_q_school = p_school)
    AND (
      p_review = 'published'
      OR p_q_school = p_school
      OR (SELECT content_mode FROM public.schools WHERE id = p_school) = 'staging'
    );
$$;

-- The caller's school must have bought this channel.
CREATE OR REPLACE FUNCTION private.require_school_channel(p_school UUID, p_channel TEXT)
RETURNS VOID
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public, private
AS $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.school_channels
                 WHERE school_id = p_school AND channel_id = p_channel) THEN
    RAISE EXCEPTION 'NOT_FOUND';
  END IF;
END;
$$;

CREATE OR REPLACE FUNCTION private.results_released(a public.assignments)
RETURNS BOOLEAN
LANGUAGE sql STABLE SET search_path = public, private
AS $$
  SELECT a.released_at IS NOT NULL OR CASE a.results_release
    WHEN 'after_submit' THEN TRUE
    WHEN 'after_due' THEN COALESCE(a.due_at <= now(), FALSE) OR COALESCE(a.closed_at <= now(), FALSE)
    ELSE FALSE
  END;
$$;

-- Where one student stands on one assignment.
CREATE OR REPLACE FUNCTION private.task_state(a public.assignments, s public.assignment_students)
RETURNS TEXT
LANGUAGE sql STABLE SET search_path = public, private
AS $$
  SELECT CASE
    WHEN s.submitted_at IS NOT NULL THEN 'submitted'
    WHEN s.started_at IS NOT NULL
         AND (a.closed_at IS NULL OR a.closed_at > now())
         AND (s.deadline_at IS NULL OR now() <= s.deadline_at + interval '2 minutes')
      THEN 'in_progress'
    WHEN s.started_at IS NOT NULL THEN 'time_up'   -- submitted by the next sweep
    WHEN a.opens_at > now() THEN 'upcoming'
    WHEN a.closed_at IS NOT NULL AND a.closed_at <= now() THEN 'missed'
    WHEN a.due_at IS NOT NULL AND now() > a.due_at AND NOT a.allow_late THEN 'missed'
    WHEN a.due_at IS NOT NULL AND now() > a.due_at THEN 'late'
    ELSE 'open'
  END;
$$;

-- The latest time a sitting that starts at p_start may run to.
CREATE OR REPLACE FUNCTION private.sitting_deadline(a public.assignments, p_start TIMESTAMPTZ)
RETURNS TIMESTAMPTZ
LANGUAGE sql STABLE SET search_path = public, private
AS $$
  -- LEAST ignores nulls; all nulls = no deadline.
  SELECT LEAST(
    p_start + make_interval(mins => a.time_limit_minutes),
    CASE WHEN NOT a.allow_late THEN a.due_at END,
    a.closed_at
  );
$$;

-- Marks so far for one student on one assignment.
CREATE OR REPLACE FUNCTION private.assignment_score(p_assignment UUID, p_user UUID)
RETURNS JSONB
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, private
AS $$
  SELECT jsonb_build_object(
    'awarded', COALESCE((SELECT sum(a.awarded_marks) FROM public.attempts a
                         WHERE a.assignment_id = p_assignment AND a.user_id = p_user), 0),
    'max', COALESCE((SELECT sum(i.max_marks) FROM public.assignment_items i
                     WHERE i.assignment_id = p_assignment), 0),
    'pending', (SELECT count(*) FROM public.attempts a
                WHERE a.assignment_id = p_assignment AND a.user_id = p_user
                  AND a.marking_state = 'needs_review')
  );
$$;

-- Turn a student's saved answers into attempts and close their sitting.
-- Idempotent: a second call for a submitted sitting does nothing.
CREATE OR REPLACE FUNCTION private.finalize_submission(p_assignment UUID, p_user UUID, p_reason TEXT)
RETURNS VOID
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, private
AS $$
DECLARE
  v_a public.assignments%ROWTYPE;
  v_s public.assignment_students%ROWTYPE;
  v_item RECORD;
  v_resp JSONB;
  v_blank BOOLEAN;
  v_status TEXT;
  v_state TEXT;
  v_awarded NUMERIC;
  v_no INT;
  v_at TIMESTAMPTZ;
BEGIN
  SELECT * INTO v_s FROM public.assignment_students
  WHERE assignment_id = p_assignment AND user_id = p_user FOR UPDATE;
  IF v_s.assignment_id IS NULL OR v_s.submitted_at IS NOT NULL THEN RETURN; END IF;
  SELECT * INTO v_a FROM public.assignments WHERE id = p_assignment;

  FOR v_item IN
    SELECT i.question_id, i.question_version, i.max_marks, q.kind,
           k.numeric_answer, k.correct_option
    FROM public.assignment_items i
    JOIN public.questions q ON q.id = i.question_id
    LEFT JOIN private.question_keys k
      ON k.question_id = i.question_id AND k.content_version = i.question_version
    WHERE i.assignment_id = p_assignment
    ORDER BY i.position
  LOOP
    v_resp := v_s.answers -> v_item.question_id;
    IF v_resp IS NULL OR jsonb_typeof(v_resp) <> 'object' THEN v_resp := '{}'::jsonb; END IF;
    v_blank := NOT (
      COALESCE(jsonb_typeof(v_resp -> 'final_answer') = 'number', FALSE)
      OR COALESCE(v_resp ->> 'option', '') <> ''
      OR btrim(COALESCE(v_resp ->> 'working_text', '')) <> ''
    );
    IF v_blank THEN
      v_status := 'not_auto_checked';
      v_state := 'final_answer_checked';
      v_awarded := 0;
    ELSE
      v_status := private.check_final_answer(
        v_item.kind, v_item.numeric_answer, v_item.correct_option, v_resp
      );
      IF v_item.kind = 'multiple_choice' AND v_status IN ('option_match', 'option_wrong') THEN
        v_state := 'final_answer_checked';
        v_awarded := CASE WHEN v_status = 'option_match' THEN v_item.max_marks ELSE 0 END;
      ELSE
        v_state := 'needs_review';
        v_awarded := NULL;
      END IF;
    END IF;

    SELECT COALESCE(max(attempt_no), 0) + 1 INTO v_no
    FROM public.attempts WHERE user_id = p_user AND question_id = v_item.question_id;

    INSERT INTO public.attempts (
      user_id, school_id, question_id, question_version, attempt_no, mode,
      response, final_answer_status, marking_state, awarded_marks, assignment_id
    ) VALUES (
      p_user, v_a.school_id, v_item.question_id, v_item.question_version, v_no, 'assessment',
      v_resp, v_status, v_state, v_awarded, p_assignment
    )
    ON CONFLICT (assignment_id, user_id, question_id) WHERE assignment_id IS NOT NULL
    DO NOTHING;
  END LOOP;

  -- A sitting closed by the clock counts as handed in when time ran out.
  v_at := CASE p_reason
    WHEN 'time_up' THEN LEAST(now(), COALESCE(v_s.deadline_at, now()))
    WHEN 'closed' THEN LEAST(now(), COALESCE(v_a.closed_at, now()))
    ELSE now()
  END;
  UPDATE public.assignment_students
  SET submitted_at = v_at,
      submit_reason = p_reason,
      late = (p_reason = 'student' AND v_a.due_at IS NOT NULL AND v_at > v_a.due_at)
  WHERE assignment_id = p_assignment AND user_id = p_user;
END;
$$;

-- Submit every sitting that has run out of time (optionally one school's or
-- one student's).
CREATE OR REPLACE FUNCTION private.sweep_assignments(p_school UUID DEFAULT NULL, p_user UUID DEFAULT NULL)
RETURNS VOID
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, private
AS $$
DECLARE
  r RECORD;
BEGIN
  FOR r IN
    SELECT s.assignment_id, s.user_id,
      CASE WHEN a.closed_at IS NOT NULL AND a.closed_at <= now() THEN 'closed' ELSE 'time_up' END AS reason
    FROM public.assignment_students s
    JOIN public.assignments a ON a.id = s.assignment_id
    WHERE s.submitted_at IS NULL AND s.started_at IS NOT NULL
      AND (p_school IS NULL OR a.school_id = p_school)
      AND (p_user IS NULL OR s.user_id = p_user)
      AND (
        (s.deadline_at IS NOT NULL AND now() > s.deadline_at + interval '2 minutes')
        OR (a.closed_at IS NOT NULL AND a.closed_at <= now())
      )
  LOOP
    PERFORM private.finalize_submission(r.assignment_id, r.user_id, r.reason);
  END LOOP;
END;
$$;

-- Validate a learner's answers object: question ids of this assignment only,
-- each an object with the expected fields, bounded in size.
CREATE OR REPLACE FUNCTION private.clean_answers(p_assignment UUID, p_answers JSONB)
RETURNS JSONB
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public, private
AS $$
DECLARE
  v_out JSONB := '{}'::jsonb;
  v_key TEXT;
  v_val JSONB;
  v_clean JSONB;
BEGIN
  IF p_answers IS NULL THEN RETURN '{}'::jsonb; END IF;
  IF jsonb_typeof(p_answers) <> 'object' OR octet_length(p_answers::text) > 200000 THEN
    RAISE EXCEPTION 'INVALID_RESPONSE';
  END IF;
  FOR v_key, v_val IN SELECT * FROM jsonb_each(p_answers) LOOP
    IF NOT EXISTS (SELECT 1 FROM public.assignment_items
                   WHERE assignment_id = p_assignment AND question_id = v_key) THEN
      CONTINUE;
    END IF;
    IF jsonb_typeof(v_val) <> 'object' THEN CONTINUE; END IF;
    v_clean := jsonb_strip_nulls(jsonb_build_object(
      'final_answer', CASE WHEN jsonb_typeof(v_val -> 'final_answer') = 'number'
                           THEN v_val -> 'final_answer' END,
      'unit', NULLIF(left(btrim(COALESCE(v_val ->> 'unit', '')), 40), ''),
      'working_text', NULLIF(left(COALESCE(v_val ->> 'working_text', ''), 8000), ''),
      'option', NULLIF(left(btrim(COALESCE(v_val ->> 'option', '')), 20), '')
    ));
    v_out := v_out || jsonb_build_object(v_key, v_clean);
  END LOOP;
  RETURN v_out;
END;
$$;

REVOKE ALL ON FUNCTION private.bank_channels(TEXT), private.staff_can_use(UUID, UUID, TEXT),
  private.require_school_channel(UUID, TEXT), private.results_released(public.assignments),
  private.task_state(public.assignments, public.assignment_students),
  private.sitting_deadline(public.assignments, TIMESTAMPTZ),
  private.assignment_score(UUID, UUID), private.finalize_submission(UUID, UUID, TEXT),
  private.sweep_assignments(UUID, UUID), private.clean_answers(UUID, JSONB)
  FROM PUBLIC, anon, authenticated;

-- Classes -------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.ace_classes()
RETURNS JSONB
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public, private
AS $$
DECLARE
  v_school UUID := private.require_staff(FALSE);
BEGIN
  RETURN COALESCE((
    SELECT jsonb_agg(jsonb_build_object(
      'id', k.id, 'name', k.name, 'channel_id', k.channel_id,
      'stage', c.stage, 'subject', c.subject,
      'teacher', tp.display_name, 'is_mine', k.teacher_id = auth.uid(),
      'students', (SELECT count(*) FROM public.cohort_members cm WHERE cm.cohort_id = k.id),
      'covered', (SELECT count(*) FROM public.cohort_topics ct WHERE ct.cohort_id = k.id)
    ) ORDER BY (k.teacher_id = auth.uid()) DESC, c.sort_order, lower(k.name))
    FROM public.cohorts k
    JOIN public.channels c ON c.id = k.channel_id
    LEFT JOIN public.profiles tp ON tp.user_id = k.teacher_id
    WHERE k.school_id = v_school
  ), '[]'::jsonb);
END;
$$;

CREATE OR REPLACE FUNCTION public.ace_class(p_class UUID)
RETURNS JSONB
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public, private
AS $$
DECLARE
  v_school UUID := private.require_staff(FALSE);
  v_k public.cohorts%ROWTYPE;
BEGIN
  SELECT * INTO v_k FROM public.cohorts WHERE id = p_class AND school_id = v_school;
  IF v_k.id IS NULL THEN RAISE EXCEPTION 'NOT_FOUND'; END IF;
  RETURN jsonb_build_object(
    'id', v_k.id, 'name', v_k.name, 'channel_id', v_k.channel_id,
    'members', COALESCE((
      SELECT jsonb_agg(jsonb_build_object('user_id', cm.user_id, 'name', p.display_name)
                       ORDER BY lower(p.display_name))
      FROM public.cohort_members cm JOIN public.profiles p ON p.user_id = cm.user_id
      WHERE cm.cohort_id = v_k.id
    ), '[]'::jsonb),
    'covered', COALESCE((
      SELECT jsonb_agg(ct.topic_id ORDER BY ct.topic_id)
      FROM public.cohort_topics ct WHERE ct.cohort_id = v_k.id
    ), '[]'::jsonb)
  );
END;
$$;

-- Create (p_class null) or update a class and replace its members. Only
-- students of the caller's school are kept.
CREATE OR REPLACE FUNCTION public.ace_save_class(
  p_class UUID, p_name TEXT, p_channel TEXT, p_members UUID[] DEFAULT '{}'
)
RETURNS UUID
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, private
AS $$
DECLARE
  v_school UUID := private.require_staff(FALSE);
  v_id UUID;
  v_name TEXT := btrim(COALESCE(p_name, ''));
BEGIN
  IF char_length(v_name) NOT BETWEEN 1 AND 80 THEN RAISE EXCEPTION 'INVALID_NAME'; END IF;
  PERFORM private.require_school_channel(v_school, p_channel);
  IF p_class IS NULL THEN
    INSERT INTO public.cohorts (school_id, channel_id, name, teacher_id)
    VALUES (v_school, p_channel, v_name, auth.uid())
    RETURNING id INTO v_id;
  ELSE
    UPDATE public.cohorts SET name = v_name, channel_id = p_channel
    WHERE id = p_class AND school_id = v_school
    RETURNING id INTO v_id;
    IF v_id IS NULL THEN RAISE EXCEPTION 'NOT_FOUND'; END IF;
  END IF;

  DELETE FROM public.cohort_members
  WHERE cohort_id = v_id AND user_id <> ALL (COALESCE(p_members, '{}'));
  INSERT INTO public.cohort_members (cohort_id, user_id)
  SELECT v_id, m.user_id FROM public.school_members m
  WHERE m.school_id = v_school AND m.role = 'student'
    AND m.user_id = ANY (COALESCE(p_members, '{}'))
  ON CONFLICT DO NOTHING;
  -- Covered topics must belong to the (possibly new) subject.
  DELETE FROM public.cohort_topics ct
  WHERE ct.cohort_id = v_id AND NOT EXISTS (
    SELECT 1 FROM public.topics t JOIN public.channels c ON c.profile_id = t.profile_id
    WHERE t.id = ct.topic_id AND c.id = p_channel
  );
  RETURN v_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.ace_delete_class(p_class UUID)
RETURNS VOID
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, private
AS $$
DECLARE
  v_school UUID := private.require_staff(FALSE);
BEGIN
  DELETE FROM public.cohorts WHERE id = p_class AND school_id = v_school;
  IF NOT FOUND THEN RAISE EXCEPTION 'NOT_FOUND'; END IF;
END;
$$;

-- Replace the topics a class has covered.
CREATE OR REPLACE FUNCTION public.ace_set_class_topics(p_class UUID, p_topics TEXT[])
RETURNS INT
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, private
AS $$
DECLARE
  v_school UUID := private.require_staff(FALSE);
  v_k public.cohorts%ROWTYPE;
  v_n INT;
BEGIN
  SELECT * INTO v_k FROM public.cohorts WHERE id = p_class AND school_id = v_school FOR UPDATE;
  IF v_k.id IS NULL THEN RAISE EXCEPTION 'NOT_FOUND'; END IF;
  DELETE FROM public.cohort_topics
  WHERE cohort_id = v_k.id AND topic_id <> ALL (COALESCE(p_topics, '{}'));
  INSERT INTO public.cohort_topics (cohort_id, topic_id, marked_by)
  SELECT v_k.id, t.id, auth.uid()
  FROM public.topics t JOIN public.channels c ON c.profile_id = t.profile_id
  WHERE c.id = v_k.channel_id AND t.id = ANY (COALESCE(p_topics, '{}'))
  ON CONFLICT DO NOTHING;
  SELECT count(*) INTO v_n FROM public.cohort_topics WHERE cohort_id = v_k.id;
  RETURN v_n;
END;
$$;

-- Question bank -------------------------------------------------------------------

-- The syllabus topics for a channel's quiz builder, grouped by paper in the
-- app, with how many usable questions each has.
CREATE OR REPLACE FUNCTION public.ace_bank_topics(p_channel TEXT)
RETURNS JSONB
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public, private
AS $$
DECLARE
  v_school UUID := private.require_staff(FALSE);
BEGIN
  PERFORM private.require_school_channel(v_school, p_channel);
  RETURN COALESCE((
    SELECT jsonb_agg(jsonb_build_object(
      'id', t.id, 'ref', t.syllabus_ref, 'title', t.title,
      'papers', to_jsonb(t.paper_components), 'stages', to_jsonb(t.stages),
      'prerequisite', NOT (c.stage = ANY (t.stages)),
      'questions', (
        SELECT count(*) FROM public.questions q
        WHERE q.topic_id = t.id
          AND q.channel_id IN (SELECT channel_id FROM private.bank_channels(p_channel))
          AND private.staff_can_use(v_school, q.school_id, q.review_status)
      )
    ) ORDER BY NOT (c.stage = ANY (t.stages)), t.sort_order, t.id)
    FROM public.channels c
    JOIN public.topics t ON t.profile_id = c.profile_id
    WHERE c.id = p_channel
      AND (c.stage = ANY (t.stages) OR (c.as_prerequisite_links AND 'AS' = ANY (t.stages)))
  ), '[]'::jsonb);
END;
$$;

-- Search the bank. p_topics null = every topic. p_kinds / p_difficulty null =
-- any. p_source: all | past_paper | original. With p_class, each question
-- says whether that class has already been set it; p_hide_assigned leaves
-- those out (or, without a class, anything the school has assigned).
CREATE OR REPLACE FUNCTION public.ace_question_bank(
  p_channel TEXT,
  p_topics TEXT[] DEFAULT NULL,
  p_kinds TEXT[] DEFAULT NULL,
  p_difficulty TEXT[] DEFAULT NULL,
  p_source TEXT DEFAULT 'all',
  p_search TEXT DEFAULT NULL,
  p_class UUID DEFAULT NULL,
  p_hide_assigned BOOLEAN DEFAULT FALSE,
  p_limit INT DEFAULT 50,
  p_offset INT DEFAULT 0
)
RETURNS JSONB
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public, private
AS $$
DECLARE
  v_school UUID := private.require_staff(FALSE);
  v_search TEXT := NULLIF(lower(btrim(COALESCE(p_search, ''))), '');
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
    LEFT JOIN public.lessons l ON l.id = q.lesson_id
    WHERE q.channel_id IN (SELECT channel_id FROM private.bank_channels(p_channel))
      AND private.staff_can_use(v_school, q.school_id, q.review_status)
      AND (p_topics IS NULL OR q.topic_id = ANY (p_topics))
      AND (p_kinds IS NULL OR q.kind = ANY (p_kinds))
      AND (p_difficulty IS NULL OR q.difficulty = ANY (p_difficulty))
      AND (COALESCE(p_source, 'all') = 'all'
           OR (p_source = 'past_paper' AND q.is_past_paper)
           OR (p_source = 'original' AND NOT q.is_past_paper))
      AND (v_search IS NULL
           OR position(v_search IN lower(q.prompt_markdown)) > 0
           OR position(v_search IN lower(q.id)) > 0
           OR position(v_search IN lower(COALESCE(t.title, ''))) > 0)
  ), filtered AS (
    SELECT * FROM base
    WHERE NOT COALESCE(p_hide_assigned, FALSE)
       OR (p_class IS NOT NULL AND NOT assigned_to_class)
       OR (p_class IS NULL AND assigned_count = 0)
  ), paged AS (
    SELECT *, count(*) OVER () AS total FROM filtered
    ORDER BY topic_sort NULLS LAST, topic_ref, sort_order, id
    LIMIT LEAST(GREATEST(COALESCE(p_limit, 50), 1), 200)
    OFFSET GREATEST(COALESCE(p_offset, 0), 0)
  )
  SELECT jsonb_build_object(
    'total', COALESCE((SELECT max(total) FROM paged), (SELECT count(*) FROM filtered)),
    'items', COALESCE(jsonb_agg(jsonb_build_object(
      'id', p.id, 'prompt', p.prompt_markdown, 'kind', p.kind, 'max_marks', p.max_marks,
      'difficulty', p.difficulty, 'topic_id', p.topic_id, 'topic_ref', p.topic_ref,
      'topic_title', p.topic_title, 'lesson', p.lesson_title, 'stage', p.stage,
      'review_status', p.review_status, 'is_past_paper', p.is_past_paper,
      'school_private', p.school_id IS NOT NULL, 'has_parts', jsonb_array_length(p.parts) > 1,
      'assigned_count', p.assigned_count, 'last_assigned', p.last_assigned,
      'assigned_to_class', p.assigned_to_class
    ) ORDER BY p.topic_sort NULLS LAST, p.topic_ref, p.sort_order, p.id) FILTER (WHERE p.id IS NOT NULL), '[]'::jsonb)
  ) INTO v_result
  FROM paged p;
  RETURN v_result;
END;
$$;

-- One question in full for the teacher's preview, with its approved answer.
CREATE OR REPLACE FUNCTION public.ace_bank_question(p_question TEXT)
RETURNS JSONB
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public, private
AS $$
DECLARE
  v_school UUID := private.require_staff(FALSE);
  v_q public.questions%ROWTYPE;
BEGIN
  SELECT * INTO v_q FROM public.questions WHERE id = p_question;
  IF v_q.id IS NULL
     OR NOT private.staff_can_use(v_school, v_q.school_id, v_q.review_status)
     OR NOT EXISTS (
       SELECT 1 FROM public.school_channels sc
       WHERE sc.school_id = v_school
         AND v_q.channel_id IN (SELECT channel_id FROM private.bank_channels(sc.channel_id))
     ) THEN
    RAISE EXCEPTION 'NOT_FOUND';
  END IF;
  RETURN (
    SELECT jsonb_build_object(
      'id', v_q.id, 'kind', v_q.kind, 'prompt_markdown', v_q.prompt_markdown,
      'parts', v_q.parts, 'options', v_q.options, 'max_marks', v_q.max_marks,
      'answer_unit', v_q.answer_unit, 'difficulty', v_q.difficulty,
      'provenance', v_q.provenance, 'review_status', v_q.review_status,
      'is_past_paper', v_q.is_past_paper, 'stage', v_q.stage,
      'topic', (SELECT jsonb_build_object('ref', t.syllabus_ref, 'title', t.title)
                FROM public.topics t WHERE t.id = v_q.topic_id),
      'lesson', (SELECT title FROM public.lessons WHERE id = v_q.lesson_id),
      'key', (SELECT jsonb_build_object(
                'answer', k.answer_markdown, 'worked_solution', k.worked_solution,
                'rubric', k.rubric, 'correct_option', k.correct_option,
                'value', k.numeric_answer -> 'value', 'unit', k.numeric_answer -> 'unit')
              FROM private.question_keys k
              WHERE k.question_id = v_q.id AND k.content_version = v_q.content_version)
    )
  );
END;
$$;

-- Quizzes -------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.ace_quizzes()
RETURNS JSONB
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public, private
AS $$
DECLARE
  v_school UUID := private.require_staff(FALSE);
BEGIN
  RETURN COALESCE((
    SELECT jsonb_agg(jsonb_build_object(
      'id', z.id, 'title', z.title, 'channel_id', z.channel_id,
      'stage', c.stage, 'subject', c.subject,
      'questions', (SELECT count(*) FROM public.quiz_items i WHERE i.quiz_id = z.id),
      'max_marks', (SELECT COALESCE(sum(q.max_marks), 0) FROM public.quiz_items i
                    JOIN public.questions q ON q.id = i.question_id WHERE i.quiz_id = z.id),
      'assigned', (SELECT count(*) FROM public.assignments a WHERE a.quiz_id = z.id),
      'author', p.display_name, 'is_mine', z.created_by = auth.uid(),
      'updated_at', z.updated_at
    ) ORDER BY z.updated_at DESC)
    FROM public.quizzes z
    JOIN public.channels c ON c.id = z.channel_id
    LEFT JOIN public.profiles p ON p.user_id = z.created_by
    WHERE z.school_id = v_school AND z.archived_at IS NULL
  ), '[]'::jsonb);
END;
$$;

CREATE OR REPLACE FUNCTION public.ace_quiz(p_quiz UUID)
RETURNS JSONB
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public, private
AS $$
DECLARE
  v_school UUID := private.require_staff(FALSE);
  v_z public.quizzes%ROWTYPE;
BEGIN
  SELECT * INTO v_z FROM public.quizzes
  WHERE id = p_quiz AND school_id = v_school AND archived_at IS NULL;
  IF v_z.id IS NULL THEN RAISE EXCEPTION 'NOT_FOUND'; END IF;
  RETURN jsonb_build_object(
    'id', v_z.id, 'title', v_z.title, 'instructions', v_z.instructions,
    'channel_id', v_z.channel_id, 'updated_at', v_z.updated_at,
    'assigned', (SELECT count(*) FROM public.assignments a WHERE a.quiz_id = v_z.id),
    'items', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'id', q.id, 'prompt', q.prompt_markdown, 'kind', q.kind, 'max_marks', q.max_marks,
        'difficulty', q.difficulty, 'topic_id', q.topic_id, 'topic_ref', t.syllabus_ref,
        'topic_title', t.title, 'review_status', q.review_status,
        'usable', private.staff_can_use(v_school, q.school_id, q.review_status)
      ) ORDER BY i.position)
      FROM public.quiz_items i
      JOIN public.questions q ON q.id = i.question_id
      LEFT JOIN public.topics t ON t.id = q.topic_id
      WHERE i.quiz_id = v_z.id
    ), '[]'::jsonb)
  );
END;
$$;

-- Create (p_quiz null) or update a quiz; p_questions is the full ordered list.
CREATE OR REPLACE FUNCTION public.ace_save_quiz(
  p_quiz UUID, p_channel TEXT, p_title TEXT, p_instructions TEXT, p_questions TEXT[]
)
RETURNS UUID
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, private
AS $$
DECLARE
  v_school UUID := private.require_staff(FALSE);
  v_id UUID;
  v_title TEXT := btrim(COALESCE(p_title, ''));
  v_n INT := COALESCE(cardinality(p_questions), 0);
BEGIN
  IF char_length(v_title) NOT BETWEEN 1 AND 120 THEN RAISE EXCEPTION 'INVALID_TITLE'; END IF;
  IF p_instructions IS NOT NULL AND char_length(p_instructions) > 2000 THEN
    RAISE EXCEPTION 'INVALID_INSTRUCTIONS';
  END IF;
  IF v_n = 0 THEN RAISE EXCEPTION 'EMPTY_QUIZ'; END IF;
  IF v_n > 100 THEN RAISE EXCEPTION 'TOO_MANY_QUESTIONS'; END IF;
  IF (SELECT count(DISTINCT x) FROM unnest(p_questions) x) <> v_n THEN
    RAISE EXCEPTION 'DUPLICATE_QUESTION';
  END IF;
  PERFORM private.require_school_channel(v_school, p_channel);
  IF EXISTS (
    SELECT 1 FROM unnest(p_questions) x
    LEFT JOIN public.questions q ON q.id = x
    WHERE q.id IS NULL
       OR q.channel_id NOT IN (SELECT channel_id FROM private.bank_channels(p_channel))
       OR NOT private.staff_can_use(v_school, q.school_id, q.review_status)
  ) THEN
    RAISE EXCEPTION 'QUESTION_UNAVAILABLE';
  END IF;

  IF p_quiz IS NULL THEN
    INSERT INTO public.quizzes (school_id, channel_id, title, instructions, created_by)
    VALUES (v_school, p_channel, v_title, NULLIF(btrim(p_instructions), ''), auth.uid())
    RETURNING id INTO v_id;
  ELSE
    UPDATE public.quizzes
    SET title = v_title, instructions = NULLIF(btrim(p_instructions), ''),
        channel_id = p_channel, updated_at = now()
    WHERE id = p_quiz AND school_id = v_school AND archived_at IS NULL
    RETURNING id INTO v_id;
    IF v_id IS NULL THEN RAISE EXCEPTION 'NOT_FOUND'; END IF;
    DELETE FROM public.quiz_items WHERE quiz_id = v_id;
  END IF;

  INSERT INTO public.quiz_items (quiz_id, question_id, position)
  SELECT v_id, x.q, x.n::int FROM unnest(p_questions) WITH ORDINALITY AS x(q, n);
  RETURN v_id;
END;
$$;

-- Delete a quiz. A quiz that has been assigned is archived instead, so its
-- assignments keep their history.
CREATE OR REPLACE FUNCTION public.ace_delete_quiz(p_quiz UUID)
RETURNS VOID
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, private
AS $$
DECLARE
  v_school UUID := private.require_staff(FALSE);
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.quizzes WHERE id = p_quiz AND school_id = v_school) THEN
    RAISE EXCEPTION 'NOT_FOUND';
  END IF;
  IF EXISTS (SELECT 1 FROM public.assignments WHERE quiz_id = p_quiz) THEN
    UPDATE public.quizzes SET archived_at = now() WHERE id = p_quiz;
  ELSE
    DELETE FROM public.quizzes WHERE id = p_quiz;
  END IF;
END;
$$;

-- Assignments (staff) -------------------------------------------------------------

-- Set a quiz for a class and/or named students. Returns the assignment id.
CREATE OR REPLACE FUNCTION public.ace_assign_quiz(
  p_quiz UUID,
  p_class UUID DEFAULT NULL,
  p_students UUID[] DEFAULT '{}',
  p_opens_at TIMESTAMPTZ DEFAULT NULL,
  p_due_at TIMESTAMPTZ DEFAULT NULL,
  p_time_limit INT DEFAULT NULL,
  p_allow_late BOOLEAN DEFAULT FALSE,
  p_allow_calculator BOOLEAN DEFAULT TRUE,
  p_shuffle BOOLEAN DEFAULT FALSE,
  p_results_release TEXT DEFAULT 'after_submit',
  p_title TEXT DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, private
AS $$
DECLARE
  v_school UUID := private.require_staff(FALSE);
  v_z public.quizzes%ROWTYPE;
  v_opens TIMESTAMPTZ := COALESCE(p_opens_at, now());
  v_title TEXT;
  v_id UUID;
  v_targets UUID[];
BEGIN
  SELECT * INTO v_z FROM public.quizzes
  WHERE id = p_quiz AND school_id = v_school AND archived_at IS NULL;
  IF v_z.id IS NULL THEN RAISE EXCEPTION 'NOT_FOUND'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.quiz_items WHERE quiz_id = v_z.id) THEN
    RAISE EXCEPTION 'EMPTY_QUIZ';
  END IF;
  IF EXISTS (
    SELECT 1 FROM public.quiz_items i JOIN public.questions q ON q.id = i.question_id
    WHERE i.quiz_id = v_z.id AND NOT private.staff_can_use(v_school, q.school_id, q.review_status)
  ) THEN
    RAISE EXCEPTION 'QUESTION_UNAVAILABLE';
  END IF;
  IF p_class IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM public.cohorts WHERE id = p_class AND school_id = v_school
  ) THEN
    RAISE EXCEPTION 'NOT_FOUND';
  END IF;
  IF p_due_at IS NOT NULL AND (p_due_at <= v_opens OR p_due_at <= now()) THEN
    RAISE EXCEPTION 'INVALID_DATES';
  END IF;
  IF p_results_release NOT IN ('after_submit', 'after_due', 'manual') THEN
    RAISE EXCEPTION 'INVALID_RELEASE';
  END IF;
  IF p_results_release = 'after_due' AND p_due_at IS NULL THEN RAISE EXCEPTION 'DUE_REQUIRED'; END IF;
  IF p_time_limit IS NOT NULL AND p_time_limit NOT BETWEEN 1 AND 600 THEN
    RAISE EXCEPTION 'INVALID_TIME_LIMIT';
  END IF;

  SELECT array_agg(DISTINCT m.user_id) INTO v_targets
  FROM public.school_members m
  WHERE m.school_id = v_school AND m.role = 'student'
    AND (
      m.user_id = ANY (COALESCE(p_students, '{}'))
      OR m.user_id IN (SELECT cm.user_id FROM public.cohort_members cm WHERE cm.cohort_id = p_class)
    );
  IF v_targets IS NULL THEN RAISE EXCEPTION 'NO_STUDENTS'; END IF;

  v_title := COALESCE(NULLIF(btrim(p_title), ''), v_z.title);
  IF char_length(v_title) > 120 THEN RAISE EXCEPTION 'INVALID_TITLE'; END IF;

  INSERT INTO public.assignments (
    school_id, quiz_id, channel_id, title, instructions, cohort_id, opens_at, due_at,
    time_limit_minutes, allow_late, allow_calculator, shuffle_questions, results_release, created_by
  ) VALUES (
    v_school, v_z.id, v_z.channel_id, v_title, v_z.instructions, p_class, v_opens, p_due_at,
    p_time_limit, COALESCE(p_allow_late, FALSE), COALESCE(p_allow_calculator, TRUE),
    COALESCE(p_shuffle, FALSE), p_results_release, auth.uid()
  ) RETURNING id INTO v_id;

  INSERT INTO public.assignment_items (assignment_id, question_id, question_version, position, max_marks)
  SELECT v_id, q.id, q.content_version, i.position, q.max_marks
  FROM public.quiz_items i JOIN public.questions q ON q.id = i.question_id
  WHERE i.quiz_id = v_z.id;

  INSERT INTO public.assignment_students (assignment_id, user_id)
  SELECT v_id, u FROM unnest(v_targets) u;
  RETURN v_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.ace_assignments()
RETURNS JSONB
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, private
AS $$
DECLARE
  v_school UUID := private.require_staff(FALSE);
BEGIN
  PERFORM private.sweep_assignments(v_school, NULL);
  RETURN COALESCE((
    SELECT jsonb_agg(x.j ORDER BY x.s1, x.s2)
    FROM (
      SELECT jsonb_build_object(
        'id', a.id, 'title', a.title, 'channel_id', a.channel_id,
        'stage', c.stage, 'subject', c.subject,
        'class', k.name, 'opens_at', a.opens_at, 'due_at', a.due_at,
        'time_limit', a.time_limit_minutes, 'allow_late', a.allow_late,
        'results_release', a.results_release, 'released', private.results_released(a),
        'state', st.state, 'author', p.display_name, 'is_mine', a.created_by = auth.uid(),
        'questions', (SELECT count(*) FROM public.assignment_items i WHERE i.assignment_id = a.id),
        'max_marks', (SELECT COALESCE(sum(i.max_marks), 0) FROM public.assignment_items i WHERE i.assignment_id = a.id),
        'assigned', (SELECT count(*) FROM public.assignment_students s WHERE s.assignment_id = a.id),
        'started', (SELECT count(*) FROM public.assignment_students s WHERE s.assignment_id = a.id AND s.started_at IS NOT NULL),
        'submitted', (SELECT count(*) FROM public.assignment_students s WHERE s.assignment_id = a.id AND s.submitted_at IS NOT NULL),
        'to_mark', (SELECT count(*) FROM public.attempts t WHERE t.assignment_id = a.id AND t.marking_state = 'needs_review'),
        -- Average over fully marked submissions only.
        'average', (
          SELECT round(100.0 * avg(sc.awarded / NULLIF(sc.max, 0)))
          FROM (
            SELECT s.user_id,
              (SELECT sum(t.awarded_marks) FROM public.attempts t
               WHERE t.assignment_id = a.id AND t.user_id = s.user_id) AS awarded,
              (SELECT sum(i.max_marks) FROM public.assignment_items i WHERE i.assignment_id = a.id) AS max
            FROM public.assignment_students s
            WHERE s.assignment_id = a.id AND s.submitted_at IS NOT NULL
              AND NOT EXISTS (SELECT 1 FROM public.attempts t WHERE t.assignment_id = a.id
                              AND t.user_id = s.user_id AND t.marking_state = 'needs_review')
          ) sc
        ),
        'created_at', a.created_at
      ) AS j,
      CASE st.state WHEN 'open' THEN 0 WHEN 'scheduled' THEN 1 ELSE 2 END AS s1,
      CASE WHEN st.state = 'closed'
        THEN -extract(epoch FROM COALESCE(a.closed_at, a.due_at, a.created_at))
        ELSE extract(epoch FROM COALESCE(a.due_at, a.opens_at + interval '100 years'))
      END AS s2
      FROM public.assignments a
      JOIN public.channels c ON c.id = a.channel_id
      LEFT JOIN public.cohorts k ON k.id = a.cohort_id
      LEFT JOIN public.profiles p ON p.user_id = a.created_by
      CROSS JOIN LATERAL (SELECT CASE
        WHEN a.closed_at IS NOT NULL AND a.closed_at <= now() THEN 'closed'
        WHEN a.opens_at > now() THEN 'scheduled'
        WHEN a.due_at IS NOT NULL AND a.due_at < now() AND NOT a.allow_late
             AND NOT EXISTS (SELECT 1 FROM public.assignment_students s
                             WHERE s.assignment_id = a.id AND s.started_at IS NOT NULL
                               AND s.submitted_at IS NULL) THEN 'closed'
        ELSE 'open'
      END AS state) st
      WHERE a.school_id = v_school
    ) x
  ), '[]'::jsonb);
END;
$$;

-- One assignment: settings, per-question analysis and every student's work.
CREATE OR REPLACE FUNCTION public.ace_assignment_detail(p_assignment UUID)
RETURNS JSONB
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, private
AS $$
DECLARE
  v_school UUID := private.require_staff(FALSE);
  v_a public.assignments%ROWTYPE;
BEGIN
  SELECT * INTO v_a FROM public.assignments WHERE id = p_assignment AND school_id = v_school;
  IF v_a.id IS NULL THEN RAISE EXCEPTION 'NOT_FOUND'; END IF;
  PERFORM private.sweep_assignments(v_school, NULL);
  SELECT * INTO v_a FROM public.assignments WHERE id = p_assignment;

  RETURN jsonb_build_object(
    'id', v_a.id, 'title', v_a.title, 'instructions', v_a.instructions,
    'quiz_id', v_a.quiz_id, 'channel_id', v_a.channel_id,
    'subject', (SELECT subject FROM public.channels WHERE id = v_a.channel_id),
    'stage', (SELECT stage FROM public.channels WHERE id = v_a.channel_id),
    'class', (SELECT jsonb_build_object('id', id, 'name', name) FROM public.cohorts WHERE id = v_a.cohort_id),
    'opens_at', v_a.opens_at, 'due_at', v_a.due_at, 'time_limit', v_a.time_limit_minutes,
    'allow_late', v_a.allow_late, 'allow_calculator', v_a.allow_calculator,
    'shuffle', v_a.shuffle_questions, 'results_release', v_a.results_release,
    'released_at', v_a.released_at, 'released', private.results_released(v_a),
    'closed_at', v_a.closed_at, 'created_at', v_a.created_at,
    'author', (SELECT display_name FROM public.profiles WHERE user_id = v_a.created_by),
    'server_now', now(),
    'questions', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'id', i.question_id, 'position', i.position, 'max_marks', i.max_marks,
        'prompt', q.prompt_markdown, 'kind', q.kind, 'topic_ref', t.syllabus_ref,
        'topic_title', t.title,
        'answered', (SELECT count(*) FROM public.attempts x WHERE x.assignment_id = v_a.id
                     AND x.question_id = i.question_id AND x.response <> '{}'::jsonb),
        'correct', (SELECT count(*) FROM public.attempts x WHERE x.assignment_id = v_a.id
                    AND x.question_id = i.question_id
                    AND x.final_answer_status IN ('final_answer_match', 'option_match')),
        'checked', (SELECT count(*) FROM public.attempts x WHERE x.assignment_id = v_a.id
                    AND x.question_id = i.question_id
                    AND x.final_answer_status NOT IN ('not_auto_checked')),
        'to_mark', (SELECT count(*) FROM public.attempts x WHERE x.assignment_id = v_a.id
                    AND x.question_id = i.question_id AND x.marking_state = 'needs_review'),
        'average', (SELECT round(avg(x.awarded_marks), 2) FROM public.attempts x
                    WHERE x.assignment_id = v_a.id AND x.question_id = i.question_id
                      AND x.awarded_marks IS NOT NULL)
      ) ORDER BY i.position)
      FROM public.assignment_items i
      JOIN public.questions q ON q.id = i.question_id
      LEFT JOIN public.topics t ON t.id = q.topic_id
      WHERE i.assignment_id = v_a.id
    ), '[]'::jsonb),
    'students', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'user_id', s.user_id, 'name', p.display_name,
        'state', private.task_state(v_a, s),
        'started_at', s.started_at, 'submitted_at', s.submitted_at,
        'deadline_at', s.deadline_at, 'late', s.late, 'submit_reason', s.submit_reason,
        'score', CASE WHEN s.submitted_at IS NOT NULL
                   THEN private.assignment_score(v_a.id, s.user_id) END,
        'cells', COALESCE((
          SELECT jsonb_object_agg(x.question_id, jsonb_build_object(
            'attempt_id', x.id, 'status', x.final_answer_status, 'state', x.marking_state,
            'awarded', x.awarded_marks, 'blank', x.response = '{}'::jsonb))
          FROM public.attempts x WHERE x.assignment_id = v_a.id AND x.user_id = s.user_id
        ), '{}'::jsonb)
      ) ORDER BY lower(p.display_name))
      FROM public.assignment_students s
      JOIN public.profiles p ON p.user_id = s.user_id
      WHERE s.assignment_id = v_a.id
    ), '[]'::jsonb)
  );
END;
$$;

-- Change an assignment. Null arguments leave a setting as it is.
--   p_due_at / p_clear_due: move or remove the due time
--   p_allow_late, p_results_release: change those settings
--   p_release_now: show results to students now
--   p_close_now: stop the assignment now (sittings in progress are submitted)
--   p_reopen: undo a close
--   p_add_students: set the work for more students
CREATE OR REPLACE FUNCTION public.ace_update_assignment(
  p_assignment UUID,
  p_due_at TIMESTAMPTZ DEFAULT NULL,
  p_clear_due BOOLEAN DEFAULT FALSE,
  p_allow_late BOOLEAN DEFAULT NULL,
  p_results_release TEXT DEFAULT NULL,
  p_release_now BOOLEAN DEFAULT FALSE,
  p_close_now BOOLEAN DEFAULT FALSE,
  p_reopen BOOLEAN DEFAULT FALSE,
  p_add_students UUID[] DEFAULT NULL
)
RETURNS VOID
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, private
AS $$
DECLARE
  v_school UUID := private.require_staff(FALSE);
  v_a public.assignments%ROWTYPE;
BEGIN
  SELECT * INTO v_a FROM public.assignments
  WHERE id = p_assignment AND school_id = v_school FOR UPDATE;
  IF v_a.id IS NULL THEN RAISE EXCEPTION 'NOT_FOUND'; END IF;

  IF COALESCE(p_clear_due, FALSE) THEN
    v_a.due_at := NULL;
  ELSIF p_due_at IS NOT NULL THEN
    IF p_due_at <= v_a.opens_at OR p_due_at <= now() THEN RAISE EXCEPTION 'INVALID_DATES'; END IF;
    v_a.due_at := p_due_at;
  END IF;
  IF p_allow_late IS NOT NULL THEN v_a.allow_late := p_allow_late; END IF;
  IF p_results_release IS NOT NULL THEN
    IF p_results_release NOT IN ('after_submit', 'after_due', 'manual') THEN
      RAISE EXCEPTION 'INVALID_RELEASE';
    END IF;
    v_a.results_release := p_results_release;
  END IF;
  IF v_a.results_release = 'after_due' AND v_a.due_at IS NULL THEN RAISE EXCEPTION 'DUE_REQUIRED'; END IF;
  IF COALESCE(p_release_now, FALSE) THEN v_a.released_at := COALESCE(v_a.released_at, now()); END IF;
  IF COALESCE(p_close_now, FALSE) THEN v_a.closed_at := now(); END IF;
  IF COALESCE(p_reopen, FALSE) THEN v_a.closed_at := NULL; END IF;

  UPDATE public.assignments
  SET due_at = v_a.due_at, allow_late = v_a.allow_late, results_release = v_a.results_release,
      released_at = v_a.released_at, closed_at = v_a.closed_at
  WHERE id = v_a.id;

  -- Sittings in progress follow the new due/close time (never extended past
  -- their own time limit).
  UPDATE public.assignment_students s
  SET deadline_at = private.sitting_deadline(v_a, s.started_at)
  WHERE s.assignment_id = v_a.id AND s.started_at IS NOT NULL AND s.submitted_at IS NULL;

  IF p_add_students IS NOT NULL THEN
    INSERT INTO public.assignment_students (assignment_id, user_id)
    SELECT v_a.id, m.user_id FROM public.school_members m
    WHERE m.school_id = v_school AND m.role = 'student' AND m.user_id = ANY (p_add_students)
    ON CONFLICT DO NOTHING;
  END IF;

  IF COALESCE(p_close_now, FALSE) THEN
    PERFORM private.sweep_assignments(v_school, NULL);
  END IF;
END;
$$;

-- Delete an assignment nobody has started.
CREATE OR REPLACE FUNCTION public.ace_delete_assignment(p_assignment UUID)
RETURNS VOID
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, private
AS $$
DECLARE
  v_school UUID := private.require_staff(FALSE);
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.assignments WHERE id = p_assignment AND school_id = v_school) THEN
    RAISE EXCEPTION 'NOT_FOUND';
  END IF;
  IF EXISTS (SELECT 1 FROM public.assignment_students
             WHERE assignment_id = p_assignment AND started_at IS NOT NULL) THEN
    RAISE EXCEPTION 'HAS_SUBMISSIONS';
  END IF;
  DELETE FROM public.assignments WHERE id = p_assignment;
END;
$$;

-- Assignments (learners) ----------------------------------------------------------

-- The caller's tasks: open and in progress first (soonest due first), then
-- upcoming, then finished.
CREATE OR REPLACE FUNCTION public.ace_my_tasks()
RETURNS JSONB
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, private
AS $$
DECLARE
  v_uid UUID := auth.uid();
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'NOT_AUTHENTICATED'; END IF;
  PERFORM private.sweep_assignments(NULL, v_uid);
  RETURN COALESCE((
    SELECT jsonb_agg(x.j ORDER BY x.s1, x.s2)
    FROM (
      SELECT jsonb_build_object(
        'id', a.id, 'title', a.title, 'subject', c.subject, 'stage', c.stage,
        'opens_at', a.opens_at, 'due_at', a.due_at, 'time_limit', a.time_limit_minutes,
        'allow_late', a.allow_late, 'allow_calculator', a.allow_calculator,
        'questions', (SELECT count(*) FROM public.assignment_items i WHERE i.assignment_id = a.id),
        'max_marks', (SELECT COALESCE(sum(i.max_marks), 0) FROM public.assignment_items i WHERE i.assignment_id = a.id),
        'state', st.state, 'started_at', s.started_at, 'deadline_at', s.deadline_at,
        'submitted_at', s.submitted_at, 'late', s.late,
        'released', private.results_released(a), 'results_release', a.results_release,
        'score', CASE WHEN s.submitted_at IS NOT NULL AND private.results_released(a)
                   THEN private.assignment_score(a.id, v_uid) END
      ) AS j,
      CASE st.state WHEN 'in_progress' THEN 0 WHEN 'open' THEN 1 WHEN 'late' THEN 2
                    WHEN 'upcoming' THEN 3 ELSE 4 END AS s1,
      CASE WHEN st.state IN ('submitted', 'missed', 'time_up')
        THEN -extract(epoch FROM COALESCE(s.submitted_at, a.due_at, a.created_at))
        ELSE extract(epoch FROM COALESCE(a.due_at, a.opens_at + interval '100 years'))
      END AS s2
      FROM public.assignment_students s
      JOIN public.assignments a ON a.id = s.assignment_id
      JOIN public.channels c ON c.id = a.channel_id
      CROSS JOIN LATERAL (SELECT private.task_state(a, s) AS state) st
      WHERE s.user_id = v_uid
        -- Finished work stays listed for 60 days.
        AND (st.state NOT IN ('submitted', 'missed')
             OR COALESCE(s.submitted_at, a.due_at, a.closed_at, a.created_at) > now() - interval '60 days')
    ) x
  ), '[]'::jsonb);
END;
$$;

-- Start (or resume) a sitting and get its questions. No answers or keys.
CREATE OR REPLACE FUNCTION public.ace_open_assignment(p_assignment UUID)
RETURNS JSONB
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, private
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_a public.assignments%ROWTYPE;
  v_s public.assignment_students%ROWTYPE;
  v_state TEXT;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'NOT_AUTHENTICATED'; END IF;
  PERFORM private.sweep_assignments(NULL, v_uid);
  SELECT * INTO v_s FROM public.assignment_students
  WHERE assignment_id = p_assignment AND user_id = v_uid FOR UPDATE;
  IF v_s.assignment_id IS NULL THEN RAISE EXCEPTION 'NOT_FOUND'; END IF;
  SELECT * INTO v_a FROM public.assignments WHERE id = p_assignment;

  v_state := private.task_state(v_a, v_s);
  IF v_state = 'submitted' THEN RAISE EXCEPTION 'ALREADY_SUBMITTED'; END IF;
  IF v_state = 'upcoming' THEN RAISE EXCEPTION 'NOT_OPEN'; END IF;
  IF v_state IN ('missed', 'time_up') THEN RAISE EXCEPTION 'CLOSED'; END IF;

  IF v_s.started_at IS NULL THEN
    UPDATE public.assignment_students
    SET started_at = now(), deadline_at = private.sitting_deadline(v_a, now())
    WHERE assignment_id = v_a.id AND user_id = v_uid
    RETURNING * INTO v_s;
  END IF;

  RETURN jsonb_build_object(
    'id', v_a.id, 'title', v_a.title, 'instructions', v_a.instructions,
    'subject', (SELECT subject FROM public.channels WHERE id = v_a.channel_id),
    'stage', (SELECT stage FROM public.channels WHERE id = v_a.channel_id),
    'started_at', v_s.started_at, 'deadline_at', v_s.deadline_at, 'due_at', v_a.due_at,
    'time_limit', v_a.time_limit_minutes, 'allow_calculator', v_a.allow_calculator,
    'late', v_a.due_at IS NOT NULL AND now() > v_a.due_at,
    'server_now', now(),
    'answers', v_s.answers, 'saved_at', v_s.saved_at,
    'questions', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'id', q.id, 'kind', q.kind, 'prompt_markdown', q.prompt_markdown,
        'parts', q.parts, 'options', q.options, 'max_marks', i.max_marks,
        'answer_unit', q.answer_unit,
        'workings_required', q.workings_required_for_exam_mode
      ) ORDER BY CASE WHEN v_a.shuffle_questions THEN md5(v_uid::text || i.question_id)
                      ELSE lpad(i.position::text, 6, '0') END)
      FROM public.assignment_items i
      JOIN public.questions q ON q.id = i.question_id
      WHERE i.assignment_id = v_a.id
    ), '[]'::jsonb)
  );
END;
$$;

-- Autosave. Returns {"status": "saved"} or, once time has run out,
-- {"status": "submitted"} (the last saved answers were handed in).
CREATE OR REPLACE FUNCTION public.ace_save_assignment_answers(p_assignment UUID, p_answers JSONB)
RETURNS JSONB
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, private
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_a public.assignments%ROWTYPE;
  v_s public.assignment_students%ROWTYPE;
  v_state TEXT;
  v_clean JSONB;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'NOT_AUTHENTICATED'; END IF;
  SELECT * INTO v_s FROM public.assignment_students
  WHERE assignment_id = p_assignment AND user_id = v_uid FOR UPDATE;
  IF v_s.assignment_id IS NULL THEN RAISE EXCEPTION 'NOT_FOUND'; END IF;
  SELECT * INTO v_a FROM public.assignments WHERE id = p_assignment;
  v_state := private.task_state(v_a, v_s);
  IF v_state = 'submitted' THEN RETURN jsonb_build_object('status', 'submitted'); END IF;
  IF v_state = 'time_up' THEN
    PERFORM private.finalize_submission(v_a.id, v_uid,
      CASE WHEN v_a.closed_at IS NOT NULL AND v_a.closed_at <= now() THEN 'closed' ELSE 'time_up' END);
    RETURN jsonb_build_object('status', 'submitted');
  END IF;
  IF v_state <> 'in_progress' THEN RAISE EXCEPTION 'NOT_STARTED'; END IF;

  v_clean := private.clean_answers(v_a.id, p_answers);
  UPDATE public.assignment_students SET answers = v_clean, saved_at = now()
  WHERE assignment_id = v_a.id AND user_id = v_uid;
  RETURN jsonb_build_object('status', 'saved', 'saved_at', now());
END;
$$;

-- Hand in. Answers sent after the deadline (plus a short grace for slow
-- connections) are ignored; the last autosave is used instead.
CREATE OR REPLACE FUNCTION public.ace_submit_assignment(p_assignment UUID, p_answers JSONB)
RETURNS JSONB
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, private
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_a public.assignments%ROWTYPE;
  v_s public.assignment_students%ROWTYPE;
  v_state TEXT;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'NOT_AUTHENTICATED'; END IF;
  SELECT * INTO v_s FROM public.assignment_students
  WHERE assignment_id = p_assignment AND user_id = v_uid FOR UPDATE;
  IF v_s.assignment_id IS NULL THEN RAISE EXCEPTION 'NOT_FOUND'; END IF;
  SELECT * INTO v_a FROM public.assignments WHERE id = p_assignment;
  v_state := private.task_state(v_a, v_s);

  IF v_state = 'in_progress' THEN
    UPDATE public.assignment_students
    SET answers = private.clean_answers(v_a.id, p_answers), saved_at = now()
    WHERE assignment_id = v_a.id AND user_id = v_uid;
    PERFORM private.finalize_submission(v_a.id, v_uid, 'student');
  ELSIF v_state = 'time_up' THEN
    PERFORM private.finalize_submission(v_a.id, v_uid,
      CASE WHEN v_a.closed_at IS NOT NULL AND v_a.closed_at <= now() THEN 'closed' ELSE 'time_up' END);
  ELSIF v_state <> 'submitted' THEN
    RAISE EXCEPTION 'NOT_STARTED';
  END IF;
  RETURN public.ace_assignment_result(v_a.id);
END;
$$;

-- A learner's own result. Marks, answers and worked solutions only once
-- the teacher's release rule allows.
CREATE OR REPLACE FUNCTION public.ace_assignment_result(p_assignment UUID)
RETURNS JSONB
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, private
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_a public.assignments%ROWTYPE;
  v_s public.assignment_students%ROWTYPE;
  v_released BOOLEAN;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'NOT_AUTHENTICATED'; END IF;
  PERFORM private.sweep_assignments(NULL, v_uid);
  SELECT * INTO v_s FROM public.assignment_students
  WHERE assignment_id = p_assignment AND user_id = v_uid;
  IF v_s.assignment_id IS NULL THEN RAISE EXCEPTION 'NOT_FOUND'; END IF;
  SELECT * INTO v_a FROM public.assignments WHERE id = p_assignment;
  v_released := private.results_released(v_a) AND v_s.submitted_at IS NOT NULL;

  RETURN jsonb_build_object(
    'id', v_a.id, 'title', v_a.title,
    'subject', (SELECT subject FROM public.channels WHERE id = v_a.channel_id),
    'stage', (SELECT stage FROM public.channels WHERE id = v_a.channel_id),
    'state', private.task_state(v_a, v_s),
    'submitted_at', v_s.submitted_at, 'submit_reason', v_s.submit_reason, 'late', v_s.late,
    'due_at', v_a.due_at, 'results_release', v_a.results_release,
    'released', v_released,
    'score', CASE WHEN v_released THEN private.assignment_score(v_a.id, v_uid) END,
    'questions', CASE WHEN v_s.submitted_at IS NULL THEN '[]'::jsonb ELSE COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'id', q.id, 'kind', q.kind, 'prompt_markdown', q.prompt_markdown,
        'options', q.options, 'max_marks', i.max_marks, 'answer_unit', q.answer_unit,
        'response', x.response,
        'status', CASE WHEN v_released THEN x.final_answer_status END,
        'state', x.marking_state,
        'awarded', CASE WHEN v_released THEN x.awarded_marks END,
        'review', CASE WHEN v_released THEN (
          SELECT jsonb_build_object('comment', r.comment, 'by', rp.display_name, 'at', r.created_at)
          FROM public.attempt_reviews r LEFT JOIN public.profiles rp ON rp.user_id = r.reviewer_id
          WHERE r.attempt_id = x.id ORDER BY r.created_at DESC LIMIT 1) END,
        'key', CASE WHEN v_released THEN (
          SELECT jsonb_build_object(
            'answer', k.answer_markdown, 'worked_solution', k.worked_solution,
            'correct_option', k.correct_option,
            'value', k.numeric_answer -> 'value', 'unit', k.numeric_answer -> 'unit')
          FROM private.question_keys k
          WHERE k.question_id = i.question_id AND k.content_version = i.question_version) END
      ) ORDER BY i.position)
      FROM public.assignment_items i
      JOIN public.questions q ON q.id = i.question_id
      LEFT JOIN public.attempts x
        ON x.assignment_id = v_a.id AND x.user_id = v_uid AND x.question_id = i.question_id
      WHERE i.assignment_id = v_a.id
    ), '[]'::jsonb) END
  );
END;
$$;

-- Marking queue: same as before, now names the assignment an attempt belongs
-- to, and first submits any sittings whose time has run out.
CREATE OR REPLACE FUNCTION public.ace_review_queue(p_state TEXT DEFAULT 'needs_review', p_channel TEXT DEFAULT NULL)
RETURNS JSONB
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = public, private
AS $$
DECLARE
  v_school UUID := private.require_staff(FALSE);
BEGIN
  PERFORM private.sweep_assignments(v_school, NULL);
  RETURN COALESCE((
    SELECT jsonb_agg(x.j ORDER BY x.at DESC)
    FROM (
      SELECT jsonb_build_object(
        'attempt_id', a.id, 'user_id', a.user_id, 'name', p.display_name,
        'question_id', q.id, 'question', q.prompt_markdown, 'kind', q.kind,
        'max_marks', q.max_marks, 'channel_id', q.channel_id, 'stage', c.stage, 'subject', c.subject,
        'lesson', l.title, 'attempt_no', a.attempt_no, 'status', a.final_answer_status,
        'state', a.marking_state, 'awarded', a.awarded_marks, 'at', a.created_at,
        'mode', a.mode, 'assignment_id', a.assignment_id, 'assignment', asg.title
      ) AS j, a.created_at AS at
      FROM public.attempts a
      JOIN public.profiles p ON p.user_id = a.user_id
      JOIN public.questions q ON q.id = a.question_id
      JOIN public.channels c ON c.id = q.channel_id
      LEFT JOIN public.lessons l ON l.id = q.lesson_id
      LEFT JOIN public.assignments asg ON asg.id = a.assignment_id
      WHERE a.school_id = v_school
        AND (p_state = 'all' OR a.marking_state = p_state)
        AND (p_channel IS NULL OR q.channel_id = p_channel)
      ORDER BY a.created_at DESC
      LIMIT 200
    ) x
  ), '[]'::jsonb);
END;
$$;

-- Practice is locked while a task holds the question --------------------------------
-- Practice hands back the worked solution, so a question in a task the student
-- has not handed in yet (upcoming, open, overdue or in progress) cannot be
-- practised until they have.

CREATE OR REPLACE FUNCTION private.in_pending_task(p_question TEXT, p_user UUID)
RETURNS BOOLEAN
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, private
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.assignment_items i
    JOIN public.assignments a ON a.id = i.assignment_id
    JOIN public.assignment_students s ON s.assignment_id = a.id AND s.user_id = p_user
    WHERE i.question_id = p_question
      AND private.task_state(a, s) IN ('upcoming', 'open', 'late', 'in_progress', 'time_up')
  );
$$;
REVOKE ALL ON FUNCTION private.in_pending_task(TEXT, UUID) FROM PUBLIC, anon, authenticated;

-- Practice views stay practice-only -------------------------------------------------
-- Lesson pages, practice progress, home stats and lesson reviews ignore
-- assignment attempts, so they never reveal whether an assignment answer was
-- right (or a teacher's mark) before the assignment's results are released.

CREATE OR REPLACE FUNCTION public.ace_lesson(p_lesson TEXT)
RETURNS JSONB
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public, private
AS $$
DECLARE
  v_lesson public.lessons%ROWTYPE;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'NOT_AUTHENTICATED'; END IF;
  SELECT * INTO v_lesson FROM public.lessons WHERE id = p_lesson;
  IF v_lesson.id IS NULL
     OR NOT private.can_see_content(v_lesson.channel_id, v_lesson.school_id, v_lesson.review_status) THEN
    RAISE EXCEPTION 'NOT_FOUND';
  END IF;

  RETURN jsonb_build_object(
    'id', v_lesson.id,
    'channel_id', v_lesson.channel_id,
    'stage', v_lesson.stage,
    'title', v_lesson.title,
    'minutes', v_lesson.minutes,
    'topic', (SELECT jsonb_build_object('ref', syllabus_ref, 'title', title)
              FROM public.topics WHERE id = v_lesson.topic_id),
    'objectives', to_jsonb(v_lesson.objectives),
    'prerequisites', to_jsonb(v_lesson.prerequisites),
    'explanation_markdown', v_lesson.explanation_markdown,
    'worked_example', v_lesson.worked_example,
    'common_errors', to_jsonb(v_lesson.common_errors),
    'exit_check', v_lesson.exit_check,
    'review_status', v_lesson.review_status,
    'provenance', v_lesson.provenance,
    'content_version', v_lesson.content_version,
    'questions', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'id', q.id,
        'kind', q.kind,
        'prompt_markdown', q.prompt_markdown,
        'parts', q.parts,
        'options', q.options,
        'max_marks', q.max_marks,
        'answer_unit', q.answer_unit,
        'exam_mode_response', q.exam_mode_response,
        'workings_required', q.workings_required_for_exam_mode,
        'content_version', q.content_version,
        'review_status', q.review_status,
        'attempts', (SELECT count(*) FROM public.attempts a
                     WHERE a.question_id = q.id AND a.user_id = auth.uid() AND a.assignment_id IS NULL),
        'last_status', (SELECT a.final_answer_status FROM public.attempts a
                        WHERE a.question_id = q.id AND a.user_id = auth.uid() AND a.assignment_id IS NULL
                        ORDER BY a.created_at DESC LIMIT 1),
        'in_task', private.in_pending_task(q.id, auth.uid())
      ) ORDER BY q.sort_order, q.id)
      FROM public.questions q
      WHERE q.lesson_id = v_lesson.id
        AND private.can_see_content(q.channel_id, q.school_id, q.review_status)
    ), '[]'::jsonb)
  );
END;
$$;

-- Save the learner's response, check a supported final answer on the server,
-- and in practice mode return the worked solution. Never awards marks.
CREATE OR REPLACE FUNCTION public.ace_submit_attempt(
  p_question TEXT,
  p_response JSONB,
  p_mode TEXT DEFAULT 'practice'
)
RETURNS JSONB
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, private
AS $$
DECLARE
  v_q public.questions%ROWTYPE;
  v_key private.question_keys%ROWTYPE;
  v_school UUID;
  v_status TEXT;
  v_state TEXT;
  v_attempt_no INT;
  v_id UUID;
  v_working TEXT;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'NOT_AUTHENTICATED'; END IF;
  IF p_mode NOT IN ('practice', 'assessment') THEN RAISE EXCEPTION 'INVALID_MODE'; END IF;
  IF p_response IS NULL OR jsonb_typeof(p_response) <> 'object'
     OR octet_length(p_response::text) > 20000 THEN
    RAISE EXCEPTION 'INVALID_RESPONSE';
  END IF;

  SELECT * INTO v_q FROM public.questions WHERE id = p_question;
  IF v_q.id IS NULL
     OR NOT private.can_see_content(v_q.channel_id, v_q.school_id, v_q.review_status) THEN
    RAISE EXCEPTION 'NOT_FOUND';
  END IF;
  -- Teacher-set work goes through ace_open_assignment / ace_submit_assignment.
  IF p_mode = 'assessment' THEN RAISE EXCEPTION 'ASSESSMENT_NOT_OPEN'; END IF;
  IF private.in_pending_task(v_q.id, auth.uid()) THEN RAISE EXCEPTION 'IN_TASK'; END IF;

  SELECT * INTO v_key FROM private.question_keys
  WHERE question_id = v_q.id AND content_version = v_q.content_version;

  SELECT c.school_id INTO v_school FROM private.my_channels() c
  WHERE c.channel_id = v_q.channel_id
  ORDER BY (c.school_id = v_q.school_id) DESC NULLS LAST LIMIT 1;

  v_status := private.check_final_answer(
    v_q.kind, v_key.numeric_answer, v_key.correct_option, p_response
  );
  v_working := btrim(COALESCE(p_response->>'working_text', ''));
  v_state := CASE
    WHEN v_q.kind = 'constructed_response' THEN 'needs_review'
    WHEN v_working <> '' THEN 'needs_review'   -- written method: a teacher marks it
    ELSE 'final_answer_checked'
  END;

  SELECT COALESCE(max(attempt_no), 0) + 1 INTO v_attempt_no
  FROM public.attempts WHERE user_id = auth.uid() AND question_id = v_q.id;

  INSERT INTO public.attempts (
    user_id, school_id, question_id, question_version, attempt_no, mode,
    response, final_answer_status, marking_state
  ) VALUES (
    auth.uid(), v_school, v_q.id, v_q.content_version, v_attempt_no, p_mode,
    p_response, v_status, v_state
  ) RETURNING id INTO v_id;

  RETURN jsonb_build_object(
    'attempt_id', v_id,
    'attempt_no', v_attempt_no,
    'final_answer_status', v_status,
    'marking_state', v_state,
    'awarded_marks', NULL,
    'method_marks_require_teacher', TRUE,
    -- Practice: release the approved reference after the attempt.
    'feedback', jsonb_build_object(
      'correct_answer', v_key.answer_markdown,
      'correct_value', v_key.numeric_answer->'value',
      'unit', v_key.numeric_answer->'unit',
      'worked_solution', v_key.worked_solution,
      'max_marks', v_q.max_marks
    )
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.ace_progress(p_channel TEXT)
RETURNS JSONB
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public, private
AS $$
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'NOT_AUTHENTICATED'; END IF;
  RETURN (
    SELECT jsonb_build_object(
      'questions', count(*),
      'attempted', count(*) FILTER (WHERE x.tries > 0),
      'final_answer_matched', count(*) FILTER (WHERE x.matched),
      'awaiting_teacher', count(*) FILTER (WHERE x.review)
    )
    FROM (
      SELECT q.id,
        (SELECT count(*) FROM public.attempts a WHERE a.question_id = q.id AND a.user_id = auth.uid() AND a.assignment_id IS NULL) AS tries,
        EXISTS (SELECT 1 FROM public.attempts a WHERE a.question_id = q.id AND a.user_id = auth.uid() AND a.assignment_id IS NULL
                AND a.final_answer_status IN ('final_answer_match', 'option_match')) AS matched,
        EXISTS (SELECT 1 FROM public.attempts a WHERE a.question_id = q.id AND a.user_id = auth.uid() AND a.assignment_id IS NULL
                AND a.marking_state = 'needs_review') AS review
      FROM public.questions q
      WHERE q.channel_id = p_channel
        AND private.can_see_content(q.channel_id, q.school_id, q.review_status)
    ) x
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.ace_my_reviews(p_lesson TEXT)
RETURNS JSONB
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public, private
AS $$
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'NOT_AUTHENTICATED'; END IF;
  RETURN COALESCE((
    SELECT jsonb_object_agg(x.question_id, x.review) FROM (
      SELECT DISTINCT ON (a.question_id) a.question_id,
        jsonb_build_object('awarded', r.awarded_marks, 'max', q.max_marks, 'comment', r.comment,
          'by', rp.display_name, 'at', r.created_at) AS review
      FROM public.attempts a
      JOIN public.attempt_reviews r ON r.attempt_id = a.id
      JOIN public.questions q ON q.id = a.question_id
      LEFT JOIN public.profiles rp ON rp.user_id = r.reviewer_id
      WHERE a.user_id = auth.uid() AND q.lesson_id = p_lesson AND a.assignment_id IS NULL
      ORDER BY a.question_id, r.created_at DESC
    ) x
  ), '{}'::jsonb);
END;
$$;

CREATE OR REPLACE FUNCTION public.ace_me()
RETURNS JSONB
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public, private
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_streak INT := 0;
  v_day DATE;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'NOT_AUTHENTICATED'; END IF;

  -- Consecutive days with at least one attempt, ending today or yesterday.
  v_day := (SELECT max(created_at)::date FROM public.attempts WHERE user_id = v_uid);
  IF v_day IS NOT NULL AND v_day >= current_date - 1 THEN
    WHILE EXISTS (SELECT 1 FROM public.attempts
                  WHERE user_id = v_uid AND created_at::date = v_day) LOOP
      v_streak := v_streak + 1;
      v_day := v_day - 1;
    END LOOP;
  END IF;

  RETURN jsonb_build_object(
    'user_id', v_uid,
    'display_name', (SELECT display_name FROM public.profiles WHERE user_id = v_uid),
    'platform_role', (SELECT platform_role FROM public.profiles WHERE user_id = v_uid),
    'schools', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'id', s.id, 'name', s.name, 'role', m.role, 'content_mode', s.content_mode
      ) ORDER BY s.name)
      FROM public.school_members m JOIN public.schools s ON s.id = m.school_id
      WHERE m.user_id = v_uid
    ), '[]'::jsonb),
    'stats', jsonb_build_object(
      'attempts', (SELECT count(*) FROM public.attempts WHERE user_id = v_uid),
      'questions_tried', (SELECT count(DISTINCT question_id) FROM public.attempts WHERE user_id = v_uid),
      'matched', (SELECT count(DISTINCT question_id) FROM public.attempts WHERE user_id = v_uid
                  AND assignment_id IS NULL AND final_answer_status IN ('final_answer_match', 'option_match')),
      'awaiting_teacher', (SELECT count(*) FROM public.attempts WHERE user_id = v_uid
                           AND marking_state = 'needs_review'),
      'streak_days', v_streak
    ),
    'resume', (
      SELECT jsonb_build_object(
        'lesson_id', l.id, 'title', l.title, 'channel_id', l.channel_id,
        'stage', c.stage, 'subject', c.subject
      )
      FROM public.attempts a
      JOIN public.questions q ON q.id = a.question_id
      JOIN public.lessons l ON l.id = q.lesson_id
      JOIN public.channels c ON c.id = l.channel_id
      WHERE a.user_id = v_uid
        AND private.can_see_content(l.channel_id, l.school_id, l.review_status)
      ORDER BY a.created_at DESC LIMIT 1
    ),
    'channels', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'id', c.id, 'stage', c.stage, 'subject', c.subject, 'group', c.group_label,
        'profile_id', c.profile_id,
        'syllabus', p.board || ' ' || p.syllabus_code,
        'lessons', (
          SELECT count(*) FROM public.lessons l
          WHERE l.channel_id = c.id
            AND private.can_see_content(l.channel_id, l.school_id, l.review_status)
        ),
        'questions', (
          SELECT count(*) FROM public.questions q
          WHERE q.channel_id = c.id
            AND private.can_see_content(q.channel_id, q.school_id, q.review_status)
        ),
        'attempted', (
          SELECT count(DISTINCT a.question_id) FROM public.attempts a
          JOIN public.questions q ON q.id = a.question_id
          WHERE a.user_id = v_uid AND q.channel_id = c.id
        ),
        'matched', (
          SELECT count(DISTINCT a.question_id) FROM public.attempts a
          JOIN public.questions q ON q.id = a.question_id
          WHERE a.user_id = v_uid AND q.channel_id = c.id
            AND a.assignment_id IS NULL AND a.final_answer_status IN ('final_answer_match', 'option_match')
        )
      ) ORDER BY c.sort_order)
      FROM public.channels c
      JOIN public.syllabus_profiles p ON p.id = c.profile_id
      WHERE private.is_platform_staff()
         OR c.id IN (SELECT channel_id FROM private.my_channels())
    ), '[]'::jsonb)
  );
END;
$$;

-- Grants -----------------------------------------------------------------------------

REVOKE ALL ON FUNCTION
  public.ace_classes(), public.ace_class(UUID), public.ace_save_class(UUID, TEXT, TEXT, UUID[]),
  public.ace_delete_class(UUID), public.ace_set_class_topics(UUID, TEXT[]),
  public.ace_bank_topics(TEXT),
  public.ace_question_bank(TEXT, TEXT[], TEXT[], TEXT[], TEXT, TEXT, UUID, BOOLEAN, INT, INT),
  public.ace_bank_question(TEXT),
  public.ace_quizzes(), public.ace_quiz(UUID), public.ace_save_quiz(UUID, TEXT, TEXT, TEXT, TEXT[]),
  public.ace_delete_quiz(UUID),
  public.ace_assign_quiz(UUID, UUID, UUID[], TIMESTAMPTZ, TIMESTAMPTZ, INT, BOOLEAN, BOOLEAN, BOOLEAN, TEXT, TEXT),
  public.ace_assignments(), public.ace_assignment_detail(UUID),
  public.ace_update_assignment(UUID, TIMESTAMPTZ, BOOLEAN, BOOLEAN, TEXT, BOOLEAN, BOOLEAN, BOOLEAN, UUID[]),
  public.ace_delete_assignment(UUID),
  public.ace_my_tasks(), public.ace_open_assignment(UUID),
  public.ace_save_assignment_answers(UUID, JSONB), public.ace_submit_assignment(UUID, JSONB),
  public.ace_assignment_result(UUID), public.ace_review_queue(TEXT, TEXT)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION
  public.ace_classes(), public.ace_class(UUID), public.ace_save_class(UUID, TEXT, TEXT, UUID[]),
  public.ace_delete_class(UUID), public.ace_set_class_topics(UUID, TEXT[]),
  public.ace_bank_topics(TEXT),
  public.ace_question_bank(TEXT, TEXT[], TEXT[], TEXT[], TEXT, TEXT, UUID, BOOLEAN, INT, INT),
  public.ace_bank_question(TEXT),
  public.ace_quizzes(), public.ace_quiz(UUID), public.ace_save_quiz(UUID, TEXT, TEXT, TEXT, TEXT[]),
  public.ace_delete_quiz(UUID),
  public.ace_assign_quiz(UUID, UUID, UUID[], TIMESTAMPTZ, TIMESTAMPTZ, INT, BOOLEAN, BOOLEAN, BOOLEAN, TEXT, TEXT),
  public.ace_assignments(), public.ace_assignment_detail(UUID),
  public.ace_update_assignment(UUID, TIMESTAMPTZ, BOOLEAN, BOOLEAN, TEXT, BOOLEAN, BOOLEAN, BOOLEAN, UUID[]),
  public.ace_delete_assignment(UUID),
  public.ace_my_tasks(), public.ace_open_assignment(UUID),
  public.ace_save_assignment_answers(UUID, JSONB), public.ace_submit_assignment(UUID, JSONB),
  public.ace_assignment_result(UUID), public.ace_review_queue(TEXT, TEXT)
  TO authenticated;
