import { Router, type Request, type Response } from "express";
import multer from "multer";
import fs from "node:fs/promises";
import path from "node:path";
import { z } from "zod";
import { query } from "../../config/db.js";
import { asyncHandler } from "../../utils/asyncHandler.js";
import { HttpError } from "../../utils/httpError.js";
import { requireAuth, requireIeltsStaff } from "../../middleware/auth.js";
import { validate } from "../../middleware/validate.js";
import { canAccessIeltsStaff, isAdmin, isTeacher } from "../../lib/roles.js";
import { loadTeachingField } from "../../lib/teaching-field.js";
import {
  buildMaterialFileUrl,
  materialFileOnDisk,
  parseMaterialPath,
  verifyMaterialFileToken,
} from "../../lib/material-files.js";

const upload = multer({
  storage: multer.memoryStorage(),
  limits: { fileSize: 50 * 1024 * 1024 },
});

const router = Router();

// POST /files/upload — multipart form: file + path
router.post(
  "/upload",
  requireAuth,
  requireIeltsStaff,
  upload.single("file"),
  asyncHandler(async (req: Request, res: Response) => {
    const file = req.file;
    if (!file) throw HttpError.badRequest("Missing file");
    const { kind, rel } = parseMaterialPath(typeof req.body?.path === "string" ? req.body.path : "");
    if (kind === "materials" && !isAdmin(req.user!.role)) {
      throw HttpError.forbidden("Admin only");
    }

    const dest = materialFileOnDisk(rel);
    await fs.mkdir(path.dirname(dest), { recursive: true });
    await fs.writeFile(dest, file.buffer);

    res.json({ success: true, path: rel, message: "Upload successful" });
  }),
);

const signedUrlSchema = z.object({
  filePath: z.string().min(1),
  materialId: z.string().uuid().optional(),
  courseId: z.string().uuid().optional(),
});

// POST /files/signed-url
router.post(
  "/signed-url",
  requireAuth,
  validate(signedUrlSchema),
  asyncHandler(async (req: Request, res: Response) => {
    const { filePath } = signedUrlSchema.parse(req.body);
    const { kind, rel } = parseMaterialPath(filePath);
    const user = req.user!;

    if (kind === "reviewers") {
      const field =
        user.teaching_field ?? (isTeacher(user.role) ? await loadTeachingField(user.sub) : null);
      if (!canAccessIeltsStaff(user.role, field)) {
        throw HttpError.forbidden("IELTS staff only");
      }
    } else if (!isAdmin(user.role)) {
      const found = await query<{ course_id: string | null }>(
        `SELECT course_id FROM materials WHERE file_url = $1 LIMIT 1`,
        [rel],
      );
      const material = found.rows[0];
      if (!material) throw HttpError.notFound("Material not found");
      if (material.course_id) {
        const enrollment = await query(
          `SELECT id FROM enrollments WHERE user_id = $1 AND course_id = $2 LIMIT 1`,
          [user.sub, material.course_id],
        );
        if (enrollment.rowCount === 0) throw HttpError.forbidden("Not enrolled in this course");
      }
    }

    res.json({ url: buildMaterialFileUrl(rel) });
  }),
);

// GET /files/download?path=&expires=&token=
router.get(
  "/download",
  asyncHandler(async (req: Request, res: Response) => {
    const { rel } = parseMaterialPath(String(req.query.path ?? ""));
    const expires = Number(req.query.expires);
    const token = String(req.query.token ?? "");
    if (!verifyMaterialFileToken(rel, expires, token)) {
      throw HttpError.forbidden("This download link has expired");
    }
    const file = materialFileOnDisk(rel);
    await fs.access(file).catch(() => {
      throw HttpError.notFound("File not found");
    });
    res.setHeader("Cache-Control", "private, no-store");
    if (rel.toLowerCase().endsWith(".pdf")) {
      res.sendFile(file);
    } else {
      res.download(file, path.basename(file));
    }
  }),
);

export default router;
