/**
 * Rename live Writing/Speaking mock quizzes to "(Archived)" and unpublish them
 * so new IELTS 16 seeds can take the original titles without deleting history.
 *
 * Usage: npx tsx src/db/archive-ielts-writing-speaking.ts
 */
import { pool, withTransaction } from "../config/db.js";

const TITLES = [
  "IELTS Writing — Mock Test 1",
  "IELTS Writing — Mock Test 2",
  "IELTS Writing — Mock Test 3",
  "IELTS Writing — Mock Test 4",
  "IELTS Writing — Mock Test 5",
  "IELTS Speaking — Mock Test 1",
  "IELTS Speaking — Mock Test 2",
  "IELTS Speaking — Mock Test 3",
  "IELTS Speaking — Mock Test 4",
  "IELTS Speaking — Mock Test 5",
];

async function main() {
  await withTransaction(async (client) => {
    for (const title of TITLES) {
      const archived = `${title} (Archived)`;
      const existing = await client.query<{ id: string; title: string }>(
        `SELECT id, title FROM reviewer_quizzes
          WHERE exam_type = 'IELTS' AND title = $1
          LIMIT 1`,
        [title],
      );
      if (!existing.rows[0]) {
        console.log(`  skip (not found): ${title}`);
        continue;
      }
      const clash = await client.query<{ id: string }>(
        `SELECT id FROM reviewer_quizzes WHERE exam_type = 'IELTS' AND title = $1 LIMIT 1`,
        [archived],
      );
      if (clash.rows[0]) {
        console.log(`  already archived: ${title}`);
        continue;
      }
      await client.query(
        `UPDATE reviewer_quizzes SET
           title = $2,
           category = CASE
             WHEN category ILIKE '%Speaking%' THEN 'Speaking - Mock Test (Archived)'
             ELSE 'Writing - Mock Test (Archived)'
           END,
           is_published = false,
           updated_at = now()
         WHERE id = $1`,
        [existing.rows[0].id, archived],
      );
      console.log(`  archived: ${title} → ${archived}`);
    }
  });
  console.log("Done.");
  await pool.end();
}

main().catch(async (err) => {
  console.error(err);
  await pool.end().catch(() => undefined);
  process.exit(1);
});
