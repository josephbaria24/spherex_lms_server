"use client"

import { Textarea } from "@/components/ui/textarea"
import { WritingDataTable } from "@/components/ielts/writing-data-table"
import { cn } from "@/lib/utils"

type QuizQuestion = {
  id?: string
  prompt: string
}

function wordCount(value: string) {
  return value.trim().split(/\s+/).filter(Boolean).length
}

export function isWritingMock3Quiz(title: string, count: number) {
  return /writing\s*[—-]\s*mock test 3/i.test(title) && count >= 2
}

export function writingMock3Ids(questions: QuizQuestion[]) {
  return questions
    .slice(0, 2)
    .map((question) => question.id)
    .filter((id): id is string => Boolean(id))
}

function TaskBox({
  value,
  minimum,
  onChange,
  onFocus,
}: {
  value: string
  minimum: number
  onChange: (value: string) => void
  onFocus: () => void
}) {
  const count = wordCount(value)
  return (
    <div className="space-y-2">
      <Textarea
        value={value}
        onChange={(event) => onChange(event.target.value)}
        onFocus={onFocus}
        placeholder="Type your response here"
        className="min-h-64 resize-y border-slate-300 bg-white text-[15px] leading-7 shadow-none dark:border-border dark:bg-background"
      />
      <p className={cn("text-xs", count >= minimum ? "text-teal-700 dark:text-teal-300" : "text-slate-500")}>
        {count} / {minimum} words. This checks length only. It is not an examiner score.
      </p>
    </div>
  )
}

export function WritingMock3Paper({
  questions,
  answers,
  onAnswer,
  onFocus,
  inputRef,
}: {
  questions: QuizQuestion[]
  answers: Record<string, string>
  onAnswer: (id: string, value: string) => void
  onFocus: (index: number) => void
  inputRef: (index: number, el: HTMLElement | null) => void
}) {
  const task1 = questions[0]
  const task2 = questions[1]
  if (!task1?.id || !task2?.id) return null

  return (
    <div className="space-y-10 rounded-xl border border-slate-200 bg-white px-4 py-6 text-slate-800 shadow-sm dark:border-border dark:bg-card dark:text-slate-100 sm:px-8">
      <h1 className="text-2xl font-bold uppercase tracking-wide text-[#1a237e] dark:text-indigo-200 sm:text-3xl">
        Academic Writing Practice Test 3
      </h1>

      <section ref={(el) => inputRef(0, el)} className="scroll-mt-56 space-y-4">
        <h2 className="text-xl font-bold uppercase tracking-wide text-[#1a237e] dark:text-indigo-200">
          Writing Task 1
        </h2>
        <p>You should spend about 20 minutes on this task.</p>
        <p>
          <strong>
            The tables below show how people in a coastal town travelled to work in 2010 and 2024, and
            the average journey time for each method.
          </strong>
        </p>
        <p>
          <strong>Write a report for a university lecturer describing the information below.</strong>
        </p>
        <p>You should write at least 150 words.</p>
        <div className="space-y-6">
          <WritingDataTable
            title="Share of commuters (%)"
            headers={["Transport", "2010", "2024"]}
            rows={[
              ["Car", "62", "41"],
              ["Bus", "18", "22"],
              ["Train", "11", "24"],
              ["Bicycle", "5", "9"],
              ["Walking", "4", "4"],
            ]}
          />
          <WritingDataTable
            title="Average journey time (minutes)"
            headers={["Transport", "2010", "2024"]}
            rows={[
              ["Car", "34", "41"],
              ["Bus", "28", "26"],
              ["Train", "22", "19"],
              ["Bicycle", "18", "18"],
              ["Walking", "12", "12"],
            ]}
          />
        </div>
        <TaskBox
          value={answers[task1.id] ?? ""}
          minimum={150}
          onChange={(value) => onAnswer(task1.id!, value)}
          onFocus={() => onFocus(0)}
        />
      </section>

      <section
        ref={(el) => inputRef(1, el)}
        className="scroll-mt-56 space-y-4 border-t border-slate-200 pt-8 dark:border-border"
      >
        <h2 className="text-xl font-bold uppercase tracking-wide text-[#1a237e] dark:text-indigo-200">
          Writing Task 2
        </h2>
        <p>You should spend about 40 minutes on this task.</p>
        <p>
          <strong>
            In many countries, people are living longer. What problems does this cause for society, and
            what can governments and individuals do to address them?
          </strong>
        </p>
        <p>You should write at least 250 words.</p>
        <TaskBox
          value={answers[task2.id] ?? ""}
          minimum={250}
          onChange={(value) => onAnswer(task2.id!, value)}
          onFocus={() => onFocus(1)}
        />
      </section>
    </div>
  )
}
