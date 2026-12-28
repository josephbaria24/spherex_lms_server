import { query } from "../config/db.js";
import { HttpError } from "../utils/httpError.js";

export type ReviewSkill = "writing" | "speaking";

export type ReviewCriterion = { id: string; label: string; description: string };

export type ReviewSection = {
  id: string;
  label: string;
  weight: number;
  question_id: string | null;
  criteria: ReviewCriterion[];
};

export type ReviewRubric = { skill: ReviewSkill; sections: ReviewSection[] };

export type StoredReview = {
  skill: ReviewSkill;
  sections: Array<{
    id: string;
    label: string;
    weight: number;
    average: number;
    scores: Array<{ id: string; label: string; score: number }>;
  }>;
  overall: number;
  feedback: string;
  reviewed_by: string;
  reviewed_at: string;
};

const COHERENCE = {
  id: "coherence",
  label: "Coherence and Cohesion",
  description: "Logical organisation, paragraphing, and linking between ideas.",
};
const LEXICAL = {
  id: "lexical",
  label: "Lexical Resource",
  description: "Range and accuracy of vocabulary.",
};
const GRAMMAR = {
  id: "grammar",
  label: "Grammatical Range and Accuracy",
  description: "Range and accuracy of sentence structures.",
};

const WRITING_TASK_1: ReviewCriterion[] = [
  {
    id: "task",
    label: "Task Achievement",
    description: "Covers the key features of the information clearly and accurately.",
  },
  COHERENCE,
  LEXICAL,
  GRAMMAR,
];
const WRITING_TASK_2: ReviewCriterion[] = [
  {
    id: "task",
    label: "Task Response",
    description: "Answers every part of the question and supports a clear position.",
  },
  COHERENCE,
  LEXICAL,
  GRAMMAR,
];
const SPEAKING: ReviewCriterion[] = [
  {
    id: "fluency",
    label: "Fluency and Coherence",
    description: "Speaks at length without long pauses and links ideas logically.",
  },
  LEXICAL,
  GRAMMAR,
  {
    id: "pronunciation",
    label: "Pronunciation",
    description: "Clear speech with effective stress, rhythm, and intonation.",
  },
];

let columnReady: Promise<void> | null = null;

export function ensureReviewColumn(): Promise<void> {
  columnReady ??= query(`ALTER TABLE reviewer_quiz_attempts ADD COLUMN IF NOT EXISTS review JSONB`)
    .then(() => undefined)
    .catch((err) => {
      columnReady = null;
      throw err;
    });
  return columnReady;
}

/** SQL condition: quiz `q` is an IELTS Writing or Speaking set that needs a trainer's score. */
export const NEEDS_REVIEW_SQL = `(
  q.exam_type = 'IELTS'
  AND EXISTS (
    SELECT 1 FROM reviewer_quiz_questions qq
     WHERE qq.quiz_id = q.id AND qq.question_type IN ('written_response', 'audio_response')
  )
  AND NOT EXISTS (
    SELECT 1 FROM reviewer_quiz_questions qq
     WHERE qq.quiz_id = q.id AND qq.question_type NOT IN ('written_response', 'audio_response')
  )
)`;

export const PENDING_REVIEW_SQL = `(a.review IS NULL AND ${NEEDS_REVIEW_SQL})`;

export function reviewSkill(
  examType: string,
  questions: Array<{ question_type: string }>,
): ReviewSkill | null {
  if (examType !== "IELTS" || questions.length === 0) return null;
  if (questions.every((q) => q.question_type === "written_response")) return "writing";
  if (questions.every((q) => q.question_type === "audio_response")) return "speaking";
  return null;
}

function writingTaskNumber(
  question: { prompt: string; correct_option_id: string },
  quizLabel: string,
  index: number,
  total: number,
): 1 | 2 {
  const fromPrompt = question.prompt.match(/task\s*([12])/i);
  if (fromPrompt) return fromPrompt[1] === "1" ? 1 : 2;
  if (total === 1) {
    const fromQuiz = quizLabel.match(/task\s*([12])/i);
    if (fromQuiz) return fromQuiz[1] === "1" ? 1 : 2;
    return Number.parseInt(question.correct_option_id, 10) >= 250 ? 2 : 1;
  }
  return index === 0 ? 1 : 2;
}

export function buildRubric(
  quiz: { exam_type: string; title: string; category: string | null },
  questions: Array<{ id: string; prompt: string; question_type: string; correct_option_id: string }>,
): ReviewRubric | null {
  const skill = reviewSkill(quiz.exam_type, questions);
  if (!skill) return null;
  if (skill === "speaking") {
    return {
      skill,
      sections: [{ id: "speaking", label: "Speaking", weight: 1, question_id: null, criteria: SPEAKING }],
    };
  }
  const quizLabel = `${quiz.title} ${quiz.category ?? ""}`;
  const tasks = questions.map((q, i) => writingTaskNumber(q, quizLabel, i, questions.length));
  const weighted = questions.length === 2 && tasks[0] === 1 && tasks[1] === 2;
  return {
    skill,
    sections: questions.map((q, i) => ({
      id: q.id,
      label: `Task ${tasks[i]}`,
      // IELTS counts Writing Task 2 twice as much as Task 1.
      weight: weighted && i === 1 ? 2 : 1,
      question_id: q.id,
      criteria: tasks[i] === 1 ? WRITING_TASK_1 : WRITING_TASK_2,
    })),
  };
}

/** Nearest half band; .25 and .75 round up. */
export function roundBand(value: number): number {
  return Math.round(value * 2 + 1e-9) / 2;
}

export function computeReview(
  rubric: ReviewRubric,
  scores: Record<string, Record<string, number>>,
): Pick<StoredReview, "skill" | "sections" | "overall"> {
  let weightedSum = 0;
  let weightTotal = 0;
  const sections = rubric.sections.map((section) => {
    const given = scores[section.id] ?? {};
    const rows = section.criteria.map((criterion) => {
      const score = given[criterion.id];
      if (typeof score !== "number" || score < 0 || score > 9 || !Number.isInteger(score * 2)) {
        throw HttpError.badRequest(`Enter a score for ${section.label}: ${criterion.label}`);
      }
      return { id: criterion.id, label: criterion.label, score };
    });
    const average = rows.reduce((sum, row) => sum + row.score, 0) / rows.length;
    weightedSum += average * section.weight;
    weightTotal += section.weight;
    return { id: section.id, label: section.label, weight: section.weight, average, scores: rows };
  });
  return { skill: rubric.skill, sections, overall: roundBand(weightedSum / weightTotal) };
}
