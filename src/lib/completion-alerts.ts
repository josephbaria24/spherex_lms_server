import { query } from "../config/db.js";
import { sendMail } from "./mailer.js";

/**
 * Petrosphere staff notified on learner milestones:
 * account created, course access request, receipt upload, course/IELTS finished.
 */
export const STAFF_COMPLETION_EMAILS = [
  "jlb@petrosphere.com.ph",
  "jmm@petrosphere.com.ph",
  "sales@petrosphere.com.ph",
  "training@petrosphere.com.ph",
  "josephbaria89@gmail.com",
] as const;

export function staffRecipients(extra: string[] = []): string {
  return [
    ...new Set(
      [...STAFF_COMPLETION_EMAILS, ...extra]
        .map((e) => e.trim().toLowerCase())
        .filter(Boolean),
    ),
  ].join(", ");
}

async function loadLearner(userId: string): Promise<{ name: string; email: string }> {
  const result = await query<{
    full_name: string | null;
    name: string | null;
    email: string;
  }>(`SELECT full_name, name, email FROM users WHERE id = $1`, [userId]);
  const row = result.rows[0];
  return {
    name: row?.full_name?.trim() || row?.name?.trim() || row?.email || "A learner",
    email: row?.email ?? "",
  };
}

/** Email staff when a learner finishes a course for the first time. */
export async function notifyStaffCourseCompleted(
  userId: string,
  courseId: string,
): Promise<void> {
  const [learner, course] = await Promise.all([
    loadLearner(userId),
    query<{ title: string }>(`SELECT title FROM courses WHERE id = $1`, [courseId]),
  ]);
  const title = course.rows[0]?.title ?? "a course";
  const subject = `Course completed — ${learner.name}`;
  const text = [
    `${learner.name} finished a course on PetroAcademy.`,
    ``,
    `Learner: ${learner.name}`,
    `Email: ${learner.email || "—"}`,
    `Course: ${title}`,
    `Finished: ${new Date().toISOString()}`,
    ``,
    `Open Admin → Users to review their progress.`,
  ].join("\n");

  try {
    await sendMail({
      to: staffRecipients(),
      replyTo: learner.email || undefined,
      subject,
      text,
    });
  } catch (err) {
    console.error("[completion-alerts] course email failed:", err);
  }
}

/** Email staff when a learner earns the IELTS preparation certificate. */
export async function notifyStaffIeltsCompleted(
  userId: string,
  serialNumber: string,
  passedSets: number,
): Promise<void> {
  const learner = await loadLearner(userId);
  const subject = `IELTS preparation completed — ${learner.name}`;
  const text = [
    `${learner.name} finished PetroAcademy IELTS preparation.`,
    ``,
    `Learner: ${learner.name}`,
    `Email: ${learner.email || "—"}`,
    `Certificate: ${serialNumber}`,
    `Practice sets passed: ${passedSets}`,
    `Finished: ${new Date().toISOString()}`,
    ``,
    `This is a PetroAcademy preparation certificate, not an official IELTS result.`,
    `Open Admin → IELTS → Progress to review their scores.`,
  ].join("\n");

  try {
    await sendMail({
      to: staffRecipients(),
      replyTo: learner.email || undefined,
      subject,
      text,
    });
  } catch (err) {
    console.error("[completion-alerts] IELTS email failed:", err);
  }
}

/** Email staff when someone creates a PetroAcademy account. */
export async function notifyStaffAccountCreated(input: {
  userId: string;
  email: string;
  name: string;
}): Promise<void> {
  const subject = `New account — ${input.name || input.email}`;
  const text = [
    `A new PetroAcademy account was created.`,
    ``,
    `Name: ${input.name || "—"}`,
    `Email: ${input.email}`,
    `User ID: ${input.userId}`,
    `Created: ${new Date().toISOString()}`,
    ``,
    `Open Admin → Users to review the account.`,
  ].join("\n");

  try {
    await sendMail({
      to: staffRecipients(),
      replyTo: input.email || undefined,
      subject,
      text,
    });
  } catch (err) {
    console.error("[completion-alerts] account email failed:", err);
  }
}

/** Email staff when someone requests paid course access. */
export async function notifyStaffCourseAccessRequested(input: {
  transactionNumber: string;
  courseTitle: string;
  fullName: string;
  email: string;
  amountLabel: string;
}): Promise<void> {
  const subject = `New course access request — ${input.transactionNumber}`;
  const text = [
    `New course access request on PetroAcademy.`,
    ``,
    `Course: ${input.courseTitle}`,
    `Requester: ${input.fullName}`,
    `Email: ${input.email}`,
    `Amount: ${input.amountLabel}`,
    `Transaction: ${input.transactionNumber}`,
    `Requested: ${new Date().toISOString()}`,
    ``,
    `Open Admin → Payment requests to review.`,
  ].join("\n");

  try {
    await sendMail({
      to: staffRecipients(),
      replyTo: input.email || undefined,
      subject,
      text,
    });
  } catch (err) {
    console.error("[completion-alerts] access-request email failed:", err);
  }
}

/** Email staff when a payment receipt is uploaded for review. */
export async function notifyStaffReceiptUploaded(input: {
  transactionNumber: string;
  courseTitle: string;
  fullName: string;
  email: string;
}): Promise<void> {
  const subject = `Receipt uploaded — ${input.transactionNumber}`;
  const text = [
    `${input.fullName} uploaded a payment receipt.`,
    ``,
    `Course: ${input.courseTitle}`,
    `Email: ${input.email}`,
    `Transaction: ${input.transactionNumber}`,
    `Uploaded: ${new Date().toISOString()}`,
    ``,
    `Open Admin → Payment requests to approve or reject.`,
  ].join("\n");

  try {
    await sendMail({
      to: staffRecipients(),
      replyTo: input.email || undefined,
      subject,
      text,
    });
  } catch (err) {
    console.error("[completion-alerts] receipt email failed:", err);
  }
}
