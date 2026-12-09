"use client"

import type { ReactNode } from "react"

type QuizQuestion = {
  id?: string
}

type SpeakingPart = {
  heading: string
  minutes: string
  prompt: string
  points: string[]
}

const TESTS: Record<1 | 2 | 3 | 4 | 5, { title: string; parts: SpeakingPart[] }> = {
  1: {
    title: "Academic Speaking Practice Test 1",
    parts: [
      {
        heading: "Part 1",
        minutes: "4–5 minutes",
        prompt: "Answer these questions about where you live. Give a short answer of two or three sentences for each one.",
        points: [
          "Do you live in a busy area or a quiet one?",
          "What do people in your neighbourhood usually do in the evening?",
          "Is there a park, market, or café near your home that you use?",
          "Would you like to live in a different kind of place in the future?",
        ],
      },
      {
        heading: "Part 2",
        minutes: "3–4 minutes, including 1 minute to prepare",
        prompt: "Describe a public place in your town where you like to spend time.",
        points: [
          "where it is",
          "how often you go there",
          "what you do there",
          "and explain why you enjoy that place",
        ],
      },
      {
        heading: "Part 3",
        minutes: "4–5 minutes",
        prompt: "We have been talking about public places. Discuss these questions with longer answers.",
        points: [
          "Why do cities need places that everyone can use?",
          "How have town centres changed where you live?",
          "Should local governments charge an entrance fee for parks?",
        ],
      },
    ],
  },
  2: {
    title: "Academic Speaking Practice Test 2",
    parts: [
      {
        heading: "Part 1",
        minutes: "4–5 minutes",
        prompt: "Answer these questions about food. Give a short answer of two or three sentences for each one.",
        points: [
          "How often do you cook a meal at home?",
          "What is a dish you eat regularly?",
          "Do you prefer eating at home or in a restaurant?",
          "Has the food you eat changed in the last few years?",
        ],
      },
      {
        heading: "Part 2",
        minutes: "3–4 minutes, including 1 minute to prepare",
        prompt: "Describe a meal you prepared for other people.",
        points: [
          "what you cooked",
          "who you cooked it for",
          "how you prepared it",
          "and explain how those people reacted",
        ],
      },
      {
        heading: "Part 3",
        minutes: "4–5 minutes",
        prompt: "We have been talking about meals. Discuss these questions with longer answers.",
        points: [
          "Why do some people enjoy cooking while others avoid it?",
          "What problems does wasting food cause?",
          "Should schools teach children how to cook?",
        ],
      },
    ],
  },
  3: {
    title: "Academic Speaking Practice Test 3",
    parts: [
      {
        heading: "Part 1",
        minutes: "4–5 minutes",
        prompt: "Answer these questions about studying. Give a short answer of two or three sentences for each one.",
        points: [
          "What subject are you studying now, or what did you study most recently?",
          "Do you prefer to study in the morning or in the evening?",
          "Where do you usually do your work?",
          "How do you remember new information?",
        ],
      },
      {
        heading: "Part 2",
        minutes: "3–4 minutes, including 1 minute to prepare",
        prompt: "Describe a class or course that you found useful.",
        points: [
          "what the class was about",
          "who taught it",
          "what you had to do",
          "and explain why it was useful to you",
        ],
      },
      {
        heading: "Part 3",
        minutes: "4–5 minutes",
        prompt: "We have been talking about learning. Discuss these questions with longer answers.",
        points: [
          "What are the advantages of studying with a teacher rather than alone?",
          "Do exams show what a student has learned?",
          "Why do some adults return to study later in life?",
        ],
      },
    ],
  },
  4: {
    title: "Academic Speaking Practice Test 4",
    parts: [
      {
        heading: "Part 1",
        minutes: "4–5 minutes",
        prompt: "Answer these questions about work. Give a short answer of two or three sentences for each one.",
        points: [
          "Do you work, study, or do both at the moment?",
          "What kind of workplace would you like?",
          "Do you prefer working alone or with other people?",
          "Is it important for you to enjoy your job?",
        ],
      },
      {
        heading: "Part 2",
        minutes: "3–4 minutes, including 1 minute to prepare",
        prompt: "Describe a job you would like to have in the future.",
        points: [
          "what the job is",
          "what skills it needs",
          "how you could prepare for it",
          "and explain why that job appeals to you",
        ],
      },
      {
        heading: "Part 3",
        minutes: "4–5 minutes",
        prompt: "We have been talking about jobs. Discuss these questions with longer answers.",
        points: [
          "Which matters more to most people, salary or job satisfaction?",
          "Why do some people change careers?",
          "What are the advantages and disadvantages of working from home?",
        ],
      },
    ],
  },
  5: {
    title: "Academic Speaking Practice Test 5",
    parts: [
      {
        heading: "Part 1",
        minutes: "4–5 minutes",
        prompt: "Answer these questions about journeys. Give a short answer of two or three sentences for each one.",
        points: [
          "How do you usually travel around your town?",
          "Do you enjoy long journeys?",
          "What do you take with you when you travel overnight?",
          "Is there a place in your country you would like to visit?",
        ],
      },
      {
        heading: "Part 2",
        minutes: "3–4 minutes, including 1 minute to prepare",
        prompt: "Describe a short trip you took inside your own country.",
        points: [
          "where you went",
          "who you went with",
          "what you did there",
          "and explain whether you would go again",
        ],
      },
      {
        heading: "Part 3",
        minutes: "4–5 minutes",
        prompt: "We have been talking about travel. Discuss these questions with longer answers.",
        points: [
          "How does tourism help a town, and how can it cause problems?",
          "Should people travel less in order to protect the environment?",
          "Why do some people prefer to travel alone?",
        ],
      },
    ],
  },
}

export function speakingMockNumber(title: string, count: number) {
  const match = title.match(/speaking\s*[—-]\s*mock test\s*([1-5])/i)
  if (!match || count < 3) return 0
  const number = Number(match[1])
  return number >= 1 && number <= 5 ? number : 0
}

export function speakingMockIds(questions: QuizQuestion[]) {
  return questions
    .slice(0, 3)
    .map((question) => question.id)
    .filter((id): id is string => Boolean(id))
}

export function SpeakingMockPaper({
  test,
  onFocus,
  inputRef,
  renderAudio,
}: {
  test: 1 | 2 | 3 | 4 | 5
  onFocus: (index: number) => void
  inputRef: (index: number, el: HTMLElement | null) => void
  renderAudio: (index: number) => ReactNode
}) {
  const paper = TESTS[test]

  return (
    <div className="space-y-10 rounded-xl border border-slate-200 bg-white px-4 py-6 text-slate-800 shadow-sm dark:border-border dark:bg-card dark:text-slate-100 sm:px-8">
      <div className="space-y-2">
        <h1 className="text-2xl font-bold uppercase tracking-wide text-[#1a237e] dark:text-indigo-200 sm:text-3xl">
          {paper.title}
        </h1>
        <p>
          This practice follows the usual three-part speaking test and allows 15 minutes. Record each
          part separately. Speak for at least 60 seconds in each recording. This checks length only.
          It is not an examiner score.
        </p>
      </div>

      {paper.parts.map((part, index) => (
        <section
          key={part.heading}
          ref={(el) => inputRef(index, el)}
          onClick={() => onFocus(index)}
          className={
            index === 0
              ? "scroll-mt-56 space-y-4"
              : "scroll-mt-56 space-y-4 border-t border-slate-200 pt-8 dark:border-border"
          }
        >
          <h2 className="text-2xl font-bold uppercase tracking-wide text-[#1a237e] dark:text-indigo-200">
            {part.heading}
          </h2>
          <p>About {part.minutes}.</p>
          <p>
            <strong>{part.prompt}</strong>
          </p>
          {part.heading === "Part 2" ? <p>You should say:</p> : null}
          <ul className="list-disc space-y-1 pl-5">
            {part.points.map((point) => (
              <li key={point}>{point}</li>
            ))}
          </ul>
          {part.heading === "Part 2" ? (
            <p>You have one minute to prepare. You can make notes, then speak for one to two minutes.</p>
          ) : null}
          {renderAudio(index)}
        </section>
      ))}
    </div>
  )
}
