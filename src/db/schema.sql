-- SphereX LMS PostgreSQL schema
-- Idempotent: safe to run multiple times.

CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- ---------------------------------------------------------------------------
-- users
-- Merges the old Supabase auth.users (id, email, password) with the public
-- users profile table the client used (full_name, name, role, status).
-- Email is stored lower-cased; uniqueness is enforced case-insensitively.
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS users (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  email         TEXT NOT NULL,
  password_hash TEXT NOT NULL,
  full_name     TEXT,
  name          TEXT,
  role          TEXT NOT NULL DEFAULT 'student' CHECK (role IN ('admin', 'teacher', 'student', 'user')),
  teaching_field TEXT CHECK (teaching_field IS NULL OR teaching_field IN ('ielts', 'courses')),
  status        TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'inactive', 'suspended')),
  last_login_at TIMESTAMPTZ,
  last_seen_at  TIMESTAMPTZ,
  active_course_id UUID,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE UNIQUE INDEX IF NOT EXISTS users_email_lower_uidx ON users (lower(email));

-- ---------------------------------------------------------------------------
-- courses
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS courses (
  id             UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  title          TEXT NOT NULL,
  description    TEXT,
  category       TEXT,
  level          TEXT CHECK (level IN ('beginner', 'intermediate', 'advanced')),
  duration       TEXT,
  enrolled_count INTEGER NOT NULL DEFAULT 0,
  lessons        INTEGER NOT NULL DEFAULT 0,
  thumbnail      TEXT,
  image          TEXT,
  created_at     TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at     TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS courses_created_at_idx ON courses (created_at DESC);
CREATE INDEX IF NOT EXISTS courses_category_idx  ON courses (category);
CREATE INDEX IF NOT EXISTS courses_level_idx     ON courses (level);

-- ---------------------------------------------------------------------------
-- enrollments
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS enrollments (
  id               UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id          UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  course_id        UUID NOT NULL REFERENCES courses(id) ON DELETE CASCADE,
  progress_percent INTEGER NOT NULL DEFAULT 0 CHECK (progress_percent BETWEEN 0 AND 100),
  completed        BOOLEAN NOT NULL DEFAULT FALSE,
  completed_at     TIMESTAMPTZ,
  created_at       TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at       TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (user_id, course_id)
);

CREATE INDEX IF NOT EXISTS enrollments_user_idx   ON enrollments (user_id);
CREATE INDEX IF NOT EXISTS enrollments_course_idx ON enrollments (course_id);

-- ---------------------------------------------------------------------------
-- materials
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS materials (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  title       TEXT NOT NULL,
  description TEXT,
  type        TEXT NOT NULL CHECK (type IN ('IELTS', 'TOEFL', 'Technical', 'Soft Skills', 'Other')),
  category    TEXT,
  tags        TEXT[] NOT NULL DEFAULT '{}',
  file_url    TEXT NOT NULL DEFAULT '',
  uploaded_by UUID REFERENCES users(id)   ON DELETE SET NULL,
  course_id   UUID REFERENCES courses(id) ON DELETE SET NULL,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS materials_updated_at_idx ON materials (updated_at DESC);
CREATE INDEX IF NOT EXISTS materials_type_idx       ON materials (type);

-- ---------------------------------------------------------------------------
-- reviewer_materials (public exam review resources: CSE, NLE, etc.)
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS reviewer_materials (
  id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  title        TEXT NOT NULL,
  description  TEXT,
  exam_type    TEXT NOT NULL CHECK (exam_type IN ('CSE', 'NLE', 'LET', 'IELTS', 'Other')),
  category     TEXT,
  tags         TEXT[] NOT NULL DEFAULT '{}',
  file_url     TEXT NOT NULL DEFAULT '',
  external_url TEXT,
  is_published BOOLEAN NOT NULL DEFAULT true,
  uploaded_by  UUID REFERENCES users(id) ON DELETE SET NULL,
  created_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS reviewer_materials_updated_at_idx ON reviewer_materials (updated_at DESC);
CREATE INDEX IF NOT EXISTS reviewer_materials_exam_type_idx ON reviewer_materials (exam_type);
CREATE INDEX IF NOT EXISTS reviewer_materials_published_idx ON reviewer_materials (is_published)
  WHERE is_published = true;

-- ---------------------------------------------------------------------------
-- reviewer_quiz_groups (subject cards on the public Reviewers page)
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS reviewer_quiz_groups (
  id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  title        TEXT NOT NULL,
  description  TEXT,
  exam_type    TEXT NOT NULL CHECK (exam_type IN ('CSE', 'NLE', 'LET', 'IELTS', 'Other')),
  subject      TEXT NOT NULL DEFAULT 'General',
  accent_color TEXT NOT NULL DEFAULT 'slate'
                 CHECK (accent_color IN (
                   'coral', 'indigo', 'amber', 'emerald', 'rose', 'sky', 'violet', 'slate'
                 )),
  cover_url    TEXT,
  sort_order   INTEGER NOT NULL DEFAULT 0,
  is_published BOOLEAN NOT NULL DEFAULT true,
  created_by   UUID REFERENCES users(id) ON DELETE SET NULL,
  created_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- ---------------------------------------------------------------------------
-- reviewer_quizzes (public practice quizzes, e.g. CSE from PDF reviewers)
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS reviewer_quizzes (
  id             UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  material_id    UUID REFERENCES reviewer_materials(id) ON DELETE SET NULL,
  group_id       UUID REFERENCES reviewer_quiz_groups(id) ON DELETE SET NULL,
  title          TEXT NOT NULL,
  description    TEXT,
  exam_type      TEXT NOT NULL CHECK (exam_type IN ('CSE', 'NLE', 'LET', 'IELTS', 'Other')),
  category       TEXT,
  passing_score  INTEGER NOT NULL DEFAULT 70 CHECK (passing_score BETWEEN 0 AND 100),
  sort_order     INTEGER NOT NULL DEFAULT 0,
  is_published   BOOLEAN NOT NULL DEFAULT true,
  passage_html   TEXT,
  audio_url      TEXT,
  time_limit_seconds INTEGER CHECK (time_limit_seconds IS NULL OR time_limit_seconds > 0),
  created_by     UUID REFERENCES users(id) ON DELETE SET NULL,
  created_at     TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at     TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE reviewer_quizzes ADD COLUMN IF NOT EXISTS group_id UUID REFERENCES reviewer_quiz_groups(id) ON DELETE SET NULL;
ALTER TABLE reviewer_quizzes ADD COLUMN IF NOT EXISTS sort_order INTEGER NOT NULL DEFAULT 0;
ALTER TABLE reviewer_quizzes ADD COLUMN IF NOT EXISTS passage_html TEXT;
ALTER TABLE reviewer_quizzes ADD COLUMN IF NOT EXISTS audio_url TEXT;
ALTER TABLE reviewer_quizzes ADD COLUMN IF NOT EXISTS time_limit_seconds INTEGER;

CREATE TABLE IF NOT EXISTS reviewer_quiz_questions (
  id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  quiz_id           UUID NOT NULL REFERENCES reviewer_quizzes(id) ON DELETE CASCADE,
  sort_order        INTEGER NOT NULL DEFAULT 0,
  prompt            TEXT NOT NULL,
  question_type     TEXT NOT NULL DEFAULT 'multiple_choice'
                    CHECK (question_type IN ('multiple_choice', 'true_false', 'fill_blank', 'multi_select', 'written_response', 'audio_response')),
  options           JSONB NOT NULL DEFAULT '[]',
  correct_option_id TEXT NOT NULL,
  created_at        TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS reviewer_quiz_attempts (
  id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  quiz_id    UUID NOT NULL REFERENCES reviewer_quizzes(id) ON DELETE CASCADE,
  user_id    UUID REFERENCES users(id) ON DELETE SET NULL,
  score      INTEGER NOT NULL CHECK (score BETWEEN 0 AND 100),
  passed     BOOLEAN NOT NULL,
  band_score NUMERIC(3,1) CHECK (band_score IS NULL OR (band_score >= 0 AND band_score <= 9)),
  answers    JSONB NOT NULL DEFAULT '{}',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE reviewer_quiz_attempts ADD COLUMN IF NOT EXISTS review JSONB;

CREATE INDEX IF NOT EXISTS reviewer_quizzes_exam_type_idx ON reviewer_quizzes (exam_type);
CREATE INDEX IF NOT EXISTS reviewer_quizzes_published_idx ON reviewer_quizzes (is_published)
  WHERE is_published = true;
CREATE INDEX IF NOT EXISTS reviewer_quizzes_group_id_idx ON reviewer_quizzes (group_id);
CREATE INDEX IF NOT EXISTS reviewer_quiz_questions_quiz_idx ON reviewer_quiz_questions (quiz_id, sort_order);
CREATE INDEX IF NOT EXISTS reviewer_quiz_groups_exam_type_idx ON reviewer_quiz_groups (exam_type);
CREATE INDEX IF NOT EXISTS reviewer_quiz_groups_published_idx ON reviewer_quiz_groups (is_published)
  WHERE is_published = true;

-- ---------------------------------------------------------------------------
-- certificates
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS certificates (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id         UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  course_id       UUID REFERENCES courses(id) ON DELETE SET NULL,
  certificate_url TEXT,
  serial_number   TEXT,
  issued_at       TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE certificates ADD COLUMN IF NOT EXISTS serial_number TEXT;

CREATE INDEX IF NOT EXISTS certificates_user_idx ON certificates (user_id);
CREATE UNIQUE INDEX IF NOT EXISTS certificates_serial_uidx
  ON certificates (serial_number)
  WHERE serial_number IS NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS certificates_user_course_uidx
  ON certificates (user_id, course_id)
  WHERE course_id IS NOT NULL;

ALTER TABLE certificates
  ADD COLUMN IF NOT EXISTS status TEXT NOT NULL DEFAULT 'released';

CREATE TABLE IF NOT EXISTS certificate_release_settings (
  id         SMALLINT PRIMARY KEY DEFAULT 1 CHECK (id = 1),
  hold_first BOOLEAN NOT NULL DEFAULT false,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

INSERT INTO certificate_release_settings (id, hold_first)
VALUES (1, false)
ON CONFLICT (id) DO NOTHING;

-- PetroAcademy IELTS preparation certificate (not an official IELTS result)
CREATE TABLE IF NOT EXISTS ielts_completion_certificates (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id       UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  serial_number TEXT NOT NULL,
  results       JSONB NOT NULL DEFAULT '[]',
  issued_at     TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE UNIQUE INDEX IF NOT EXISTS ielts_completion_certificates_user_uidx
  ON ielts_completion_certificates (user_id);
CREATE UNIQUE INDEX IF NOT EXISTS ielts_completion_certificates_serial_uidx
  ON ielts_completion_certificates (serial_number);

CREATE TABLE IF NOT EXISTS ielts_access_grants (
  user_id    UUID PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
  granted_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS ielts_access_requests (
  id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id    UUID REFERENCES users(id) ON DELETE SET NULL,
  training   TEXT NOT NULL,
  full_name  TEXT NOT NULL,
  email      TEXT NOT NULL,
  phone      TEXT NOT NULL,
  status     TEXT NOT NULL DEFAULT 'pending'
             CHECK (status IN ('pending', 'accepted', 'rejected')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE ielts_access_requests
  ADD COLUMN IF NOT EXISTS status TEXT NOT NULL DEFAULT 'pending';

CREATE TABLE IF NOT EXISTS ielts_catalog_settings (
  id                SMALLINT PRIMARY KEY DEFAULT 1 CHECK (id = 1),
  show_answer_keys  BOOLEAN NOT NULL DEFAULT false,
  mock_session_open BOOLEAN NOT NULL DEFAULT false,
  updated_at        TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE ielts_catalog_settings
  ADD COLUMN IF NOT EXISTS mock_session_open BOOLEAN NOT NULL DEFAULT false;

CREATE TABLE IF NOT EXISTS ielts_track_interest (
  id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id    UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  track      TEXT NOT NULL CHECK (track IN ('ukvi')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (user_id, track)
);

INSERT INTO ielts_catalog_settings (id)
VALUES (1)
ON CONFLICT (id) DO NOTHING;

-- ---------------------------------------------------------------------------
-- training_sessions  (referenced by /training UI; previously mock-only)
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS training_sessions (
  id               UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  title            TEXT NOT NULL,
  course_id        UUID REFERENCES courses(id) ON DELETE SET NULL,
  scheduled_date   TIMESTAMPTZ NOT NULL,
  duration         INTEGER NOT NULL DEFAULT 60,
  instructor       TEXT,
  status           TEXT NOT NULL DEFAULT 'upcoming'
                   CHECK (status IN ('upcoming', 'ongoing', 'completed', 'cancelled')),
  participants     INTEGER NOT NULL DEFAULT 0,
  max_participants INTEGER NOT NULL DEFAULT 0,
  created_at       TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at       TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS training_sessions_scheduled_idx
  ON training_sessions (scheduled_date DESC);

-- ---------------------------------------------------------------------------
-- course_instructors  (teacher ↔ course assignment)
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS course_instructors (
  id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  course_id  UUID NOT NULL REFERENCES courses(id) ON DELETE CASCADE,
  teacher_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (course_id, teacher_id)
);

CREATE INDEX IF NOT EXISTS course_instructors_teacher_idx ON course_instructors (teacher_id);
CREATE INDEX IF NOT EXISTS course_instructors_course_idx ON course_instructors (course_id);

-- ---------------------------------------------------------------------------
-- lessons  (course content units)
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS lessons (
  id               UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  course_id        UUID NOT NULL REFERENCES courses(id) ON DELETE CASCADE,
  title            TEXT NOT NULL,
  description      TEXT,
  content          TEXT,
  sort_order       INTEGER NOT NULL DEFAULT 0,
  duration_minutes INTEGER NOT NULL DEFAULT 30,
  status           TEXT NOT NULL DEFAULT 'draft'
                   CHECK (status IN ('draft', 'published')),
  created_by       UUID REFERENCES users(id) ON DELETE SET NULL,
  created_at       TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at       TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS lessons_course_idx ON lessons (course_id, sort_order);

-- Lesson content types: text, video, articulate (Storyline/Rise), quiz
ALTER TABLE lessons
  ADD COLUMN IF NOT EXISTS content_type TEXT NOT NULL DEFAULT 'text';
ALTER TABLE lessons DROP CONSTRAINT IF EXISTS lessons_content_type_check;
ALTER TABLE lessons
  ADD CONSTRAINT lessons_content_type_check
  CHECK (content_type IN ('text', 'video', 'articulate', 'quiz'));
ALTER TABLE lessons ADD COLUMN IF NOT EXISTS video_url TEXT;
ALTER TABLE lessons ADD COLUMN IF NOT EXISTS articulate_url TEXT;
ALTER TABLE lessons ADD COLUMN IF NOT EXISTS articulate_launch_mode TEXT NOT NULL DEFAULT 'story';
ALTER TABLE lessons DROP CONSTRAINT IF EXISTS lessons_articulate_launch_mode_check;
ALTER TABLE lessons
  ADD CONSTRAINT lessons_articulate_launch_mode_check
  CHECK (articulate_launch_mode IN ('story', 'scorm'));
ALTER TABLE lessons ADD COLUMN IF NOT EXISTS parent_lesson_id UUID REFERENCES lessons(id) ON DELETE CASCADE;
CREATE INDEX IF NOT EXISTS lessons_parent_idx ON lessons (parent_lesson_id);

-- ---------------------------------------------------------------------------
-- quizzes  (1:1 with quiz-type lessons)
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS quizzes (
  id             UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  lesson_id      UUID NOT NULL UNIQUE REFERENCES lessons(id) ON DELETE CASCADE,
  title          TEXT NOT NULL,
  passing_score  INTEGER NOT NULL DEFAULT 70 CHECK (passing_score BETWEEN 0 AND 100),
  created_at     TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at     TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS quiz_questions (
  id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  quiz_id           UUID NOT NULL REFERENCES quizzes(id) ON DELETE CASCADE,
  sort_order        INTEGER NOT NULL DEFAULT 0,
  prompt            TEXT NOT NULL,
  question_type     TEXT NOT NULL DEFAULT 'multiple_choice'
                    CHECK (question_type IN ('multiple_choice', 'true_false')),
  options           JSONB NOT NULL DEFAULT '[]',
  correct_option_id TEXT NOT NULL,
  created_at        TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS quiz_questions_quiz_idx ON quiz_questions (quiz_id, sort_order);

CREATE TABLE IF NOT EXISTS quiz_attempts (
  id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  quiz_id    UUID NOT NULL REFERENCES quizzes(id) ON DELETE CASCADE,
  user_id    UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  score      INTEGER NOT NULL CHECK (score BETWEEN 0 AND 100),
  passed     BOOLEAN NOT NULL,
  answers    JSONB NOT NULL DEFAULT '{}',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS quiz_attempts_user_idx ON quiz_attempts (user_id, quiz_id);

-- Tracks when the learner's current 2-attempt quiz cycle started (reset after module retake)
CREATE TABLE IF NOT EXISTS quiz_attempt_cycles (
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  quiz_id UUID NOT NULL REFERENCES quizzes(id) ON DELETE CASCADE,
  cycle_started_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, quiz_id)
);

CREATE TABLE IF NOT EXISTS lesson_progress (
  id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id      UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  lesson_id    UUID NOT NULL REFERENCES lessons(id) ON DELETE CASCADE,
  course_id    UUID NOT NULL REFERENCES courses(id) ON DELETE CASCADE,
  completed    BOOLEAN NOT NULL DEFAULT false,
  completed_at TIMESTAMPTZ,
  updated_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (user_id, lesson_id)
);

CREATE INDEX IF NOT EXISTS lesson_progress_user_course_idx ON lesson_progress (user_id, course_id);

-- ---------------------------------------------------------------------------
-- scorm_data  (SCORM 1.2 CMI persistence per learner + lesson)
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS scorm_data (
  user_id        UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  lesson_id      UUID NOT NULL REFERENCES lessons(id) ON DELETE CASCADE,
  course_id      UUID NOT NULL REFERENCES courses(id) ON DELETE CASCADE,
  cmi            JSONB NOT NULL DEFAULT '{}',
  lesson_status  TEXT NOT NULL DEFAULT 'not attempted',
  score_raw      TEXT,
  lesson_location TEXT,
  suspend_data   TEXT,
  updated_at     TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, lesson_id)
);

CREATE INDEX IF NOT EXISTS scorm_data_course_idx ON scorm_data (course_id, user_id);

-- ---------------------------------------------------------------------------
-- evaluations  (teacher grades / feedback on enrollments)
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS evaluations (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  enrollment_id UUID NOT NULL REFERENCES enrollments(id) ON DELETE CASCADE,
  teacher_id    UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  score         INTEGER CHECK (score IS NULL OR (score BETWEEN 0 AND 100)),
  feedback      TEXT,
  status        TEXT NOT NULL DEFAULT 'pending'
                CHECK (status IN ('pending', 'graded', 'returned')),
  evaluated_at  TIMESTAMPTZ,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (enrollment_id, teacher_id)
);

CREATE INDEX IF NOT EXISTS evaluations_teacher_idx ON evaluations (teacher_id, status);
CREATE INDEX IF NOT EXISTS evaluations_enrollment_idx ON evaluations (enrollment_id);

-- ---------------------------------------------------------------------------
-- organizations  (tenant / partner orgs on SphereX)
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS organizations (
  id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name              TEXT NOT NULL,
  slug              TEXT NOT NULL,
  description       TEXT,
  logo              TEXT,
  website           TEXT,
  industry          TEXT,
  status            TEXT NOT NULL DEFAULT 'pending'
                    CHECK (status IN ('pending', 'active', 'suspended')),
  teacher_join_code TEXT NOT NULL,
  student_join_code TEXT,
  created_at        TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at        TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (slug),
  UNIQUE (teacher_join_code)
);

CREATE INDEX IF NOT EXISTS organizations_status_idx ON organizations (status);
CREATE INDEX IF NOT EXISTS organizations_slug_idx ON organizations (slug);

-- Org setup: member limits & branding (Phase 5)
ALTER TABLE organizations
  ADD COLUMN IF NOT EXISTS max_members INTEGER CHECK (max_members IS NULL OR max_members > 0);
ALTER TABLE organizations
  ADD COLUMN IF NOT EXISTS brand_primary TEXT;
ALTER TABLE organizations
  ADD COLUMN IF NOT EXISTS brand_accent TEXT;

-- Logo display tuning (padding/position in OrgLogo)
ALTER TABLE organizations
  ADD COLUMN IF NOT EXISTS logo_padding INTEGER NOT NULL DEFAULT 0
    CHECK (logo_padding >= 0 AND logo_padding <= 24);
ALTER TABLE organizations
  ADD COLUMN IF NOT EXISTS logo_position_x INTEGER NOT NULL DEFAULT 50
    CHECK (logo_position_x >= 0 AND logo_position_x <= 100);
ALTER TABLE organizations
  ADD COLUMN IF NOT EXISTS logo_position_y INTEGER NOT NULL DEFAULT 50
    CHECK (logo_position_y >= 0 AND logo_position_y <= 100);

-- Phase 6: student join codes (separate from teacher codes)
ALTER TABLE organizations
  ADD COLUMN IF NOT EXISTS student_join_code TEXT;

UPDATE organizations
   SET student_join_code = upper(substr(slug, 1, 6)) || '-STU-' || upper(substr(md5(id::text), 1, 4))
 WHERE student_join_code IS NULL;

CREATE UNIQUE INDEX IF NOT EXISTS organizations_student_join_code_uidx
  ON organizations (student_join_code)
  WHERE student_join_code IS NOT NULL;

-- ---------------------------------------------------------------------------
-- organization_members  (org-scoped roles; platform role stays on users)
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS organization_members (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
  user_id         UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  role            TEXT NOT NULL
                  CHECK (role IN ('owner', 'admin', 'teacher', 'student')),
  joined_at       TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (organization_id, user_id)
);

CREATE INDEX IF NOT EXISTS organization_members_user_idx ON organization_members (user_id);
CREATE INDEX IF NOT EXISTS organization_members_org_role_idx
  ON organization_members (organization_id, role);

-- Tenant scope for courses (nullable until backfilled / Phase 4 enforcement)
ALTER TABLE courses
  ADD COLUMN IF NOT EXISTS organization_id UUID REFERENCES organizations(id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS courses_organization_idx ON courses (organization_id);

-- When true, learners must complete each lesson in order before opening the next.
ALTER TABLE courses
  ADD COLUMN IF NOT EXISTS require_sequential_lessons BOOLEAN NOT NULL DEFAULT false;

ALTER TABLE courses
  ADD COLUMN IF NOT EXISTS allow_lesson_skip BOOLEAN NOT NULL DEFAULT false;

-- Decorative card theme (soft color palette) for course list cards
ALTER TABLE courses
  ADD COLUMN IF NOT EXISTS card_theme TEXT NOT NULL DEFAULT 'sage';

ALTER TABLE courses DROP CONSTRAINT IF EXISTS courses_card_theme_check;

UPDATE courses
SET card_theme = CASE card_theme
  WHEN 'cubes-emerald' THEN 'sage'
  WHEN 'cubes-sky' THEN 'sky'
  WHEN 'cubes-violet' THEN 'lilac'
  WHEN 'cubes-amber' THEN 'sunflower'
  WHEN 'cubes-rose' THEN 'coral'
  WHEN 'cubes-slate' THEN 'sage'
  ELSE card_theme
END
WHERE card_theme LIKE 'cubes-%';

ALTER TABLE courses ALTER COLUMN card_theme SET DEFAULT 'sage';

ALTER TABLE courses
  ADD CONSTRAINT courses_card_theme_check CHECK (card_theme IN (
    'coral', 'sunflower', 'sage', 'mint', 'sky', 'lilac'
  ));

-- Course catalog: optional price and admin-generated enrollment code
ALTER TABLE courses
  ADD COLUMN IF NOT EXISTS price_cents INTEGER NOT NULL DEFAULT 0 CHECK (price_cents >= 0);
ALTER TABLE courses
  ADD COLUMN IF NOT EXISTS enroll_code TEXT;
ALTER TABLE courses
  ADD COLUMN IF NOT EXISTS enroll_code_max_uses INTEGER
    CHECK (enroll_code_max_uses IS NULL OR enroll_code_max_uses > 0);
ALTER TABLE courses
  ADD COLUMN IF NOT EXISTS enroll_code_uses INTEGER NOT NULL DEFAULT 0
    CHECK (enroll_code_uses >= 0);
ALTER TABLE courses
  ADD COLUMN IF NOT EXISTS enroll_code_expires_at TIMESTAMPTZ;

CREATE UNIQUE INDEX IF NOT EXISTS courses_enroll_code_uidx
  ON courses (upper(enroll_code))
  WHERE enroll_code IS NOT NULL;

-- ---------------------------------------------------------------------------
-- updated_at triggers
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION set_updated_at() RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DO $$
DECLARE t TEXT;
BEGIN
  FOREACH t IN ARRAY ARRAY['users','courses','enrollments','materials','training_sessions','lessons','evaluations','organizations','quizzes']
  LOOP
    EXECUTE format('DROP TRIGGER IF EXISTS %I_set_updated_at ON %I', t, t);
    EXECUTE format(
      'CREATE TRIGGER %I_set_updated_at BEFORE UPDATE ON %I '
      'FOR EACH ROW EXECUTE FUNCTION set_updated_at()',
      t, t
    );
  END LOOP;
END$$;

-- Extend roles on existing databases (idempotent)
ALTER TABLE users DROP CONSTRAINT IF EXISTS users_role_check;
ALTER TABLE users ADD CONSTRAINT users_role_check
  CHECK (role IN ('admin', 'teacher', 'student', 'user'));

-- User profile & notification preferences
ALTER TABLE users ADD COLUMN IF NOT EXISTS phone TEXT;
ALTER TABLE users ADD COLUMN IF NOT EXISTS notify_email BOOLEAN NOT NULL DEFAULT true;
ALTER TABLE users ADD COLUMN IF NOT EXISTS notify_training BOOLEAN NOT NULL DEFAULT true;
ALTER TABLE users ADD COLUMN IF NOT EXISTS notify_course_updates BOOLEAN NOT NULL DEFAULT false;
ALTER TABLE users ADD COLUMN IF NOT EXISTS must_change_password BOOLEAN NOT NULL DEFAULT false;
ALTER TABLE users ADD COLUMN IF NOT EXISTS certificate_photo_path TEXT;
ALTER TABLE users ADD COLUMN IF NOT EXISTS email_verified BOOLEAN NOT NULL DEFAULT true;

-- ---------------------------------------------------------------------------
-- password_reset_tokens
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS password_reset_tokens (
  id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id    UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  token_hash TEXT NOT NULL,
  expires_at TIMESTAMPTZ NOT NULL,
  used_at    TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS password_reset_tokens_user_idx ON password_reset_tokens (user_id);
CREATE INDEX IF NOT EXISTS password_reset_tokens_hash_idx ON password_reset_tokens (token_hash);

-- ---------------------------------------------------------------------------
-- email_verification_codes (6-digit codes; hashed at rest)
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS email_verification_codes (
  id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id    UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  code_hash  TEXT NOT NULL,
  expires_at TIMESTAMPTZ NOT NULL,
  used_at    TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS email_verification_codes_user_idx ON email_verification_codes (user_id);
CREATE INDEX IF NOT EXISTS email_verification_codes_hash_idx ON email_verification_codes (code_hash);

-- ---------------------------------------------------------------------------
-- payment_requests (manual bank transfer + receipt upload)
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS payment_requests (
  id                     UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  transaction_number     TEXT NOT NULL,
  course_id              UUID NOT NULL REFERENCES courses(id) ON DELETE CASCADE,
  full_name              TEXT NOT NULL,
  email                  TEXT NOT NULL,
  phone                  TEXT NOT NULL,
  amount_cents           INTEGER NOT NULL CHECK (amount_cents >= 0),
  currency               TEXT NOT NULL DEFAULT 'PHP',
  status                 TEXT NOT NULL DEFAULT 'pending_payment'
    CHECK (status IN ('pending_payment', 'receipt_uploaded', 'approved', 'rejected', 'expired')),
  receipt_path           TEXT,
  receipt_uploaded_at    TIMESTAMPTZ,
  upload_token_hash      TEXT NOT NULL,
  upload_token_expires_at TIMESTAMPTZ NOT NULL,
  reviewed_by            UUID REFERENCES users(id) ON DELETE SET NULL,
  reviewed_at            TIMESTAMPTZ,
  admin_note             TEXT,
  user_id                UUID REFERENCES users(id) ON DELETE SET NULL,
  created_at             TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at             TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE UNIQUE INDEX IF NOT EXISTS payment_requests_txn_uidx ON payment_requests (transaction_number);
CREATE INDEX IF NOT EXISTS payment_requests_status_idx ON payment_requests (status, created_at DESC);
CREATE INDEX IF NOT EXISTS payment_requests_email_idx ON payment_requests (lower(email));
CREATE INDEX IF NOT EXISTS payment_requests_token_idx ON payment_requests (upload_token_hash);

DROP TRIGGER IF EXISTS payment_requests_set_updated_at ON payment_requests;
CREATE TRIGGER payment_requests_set_updated_at
  BEFORE UPDATE ON payment_requests
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- ---------------------------------------------------------------------------
-- notifications (in-app inbox)
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS notifications (
  id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id      UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  type         TEXT NOT NULL,
  title        TEXT NOT NULL,
  body         TEXT,
  link         TEXT,
  reference_id TEXT,
  read_at      TIMESTAMPTZ,
  created_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS notifications_user_created_idx
  ON notifications (user_id, created_at DESC);
CREATE INDEX IF NOT EXISTS notifications_user_unread_idx
  ON notifications (user_id)
  WHERE read_at IS NULL;
CREATE UNIQUE INDEX IF NOT EXISTS notifications_dedupe_uidx
  ON notifications (user_id, type, reference_id)
  WHERE reference_id IS NOT NULL;

-- ---------------------------------------------------------------------------
-- certificate_templates (per-course layout for the completion PDF)
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS certificate_templates (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  course_id     UUID NOT NULL UNIQUE REFERENCES courses(id) ON DELETE CASCADE,
  image_path    TEXT,
  fields        JSONB NOT NULL DEFAULT '[]'::jsonb,
  page_size     TEXT NOT NULL DEFAULT 'a4-landscape',
  canvas_width  INTEGER NOT NULL DEFAULT 842,
  canvas_height INTEGER NOT NULL DEFAULT 595,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

DROP TRIGGER IF EXISTS certificate_templates_set_updated_at ON certificate_templates;
CREATE TRIGGER certificate_templates_set_updated_at
  BEFORE UPDATE ON certificate_templates
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();
