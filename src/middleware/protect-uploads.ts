import type { Request, Response, NextFunction } from "express";
import { posix } from "node:path";
import { HttpError } from "../utils/httpError.js";
import { isAdmin } from "../lib/roles.js";

/**
 * Static uploads under /api/uploads:
 * - org logos / course covers / reviewer group covers: public (used on landing)
 * - receipts: admin only
 * - SCORM / lesson videos: authenticated users
 */
export function protectUploads(req: Request, _res: Response, next: NextFunction) {
  const path = (req.path || "").replace(/^\/+/, "");
  const first = path.split("/")[0] ?? "";

  if (
    first === "organizations" ||
    first === "courses" ||
    first === "reviewer-groups" ||
    first === "ielts-speaking"
  ) {
    next();
    return;
  }

  // Material files are only served through signed /api/files/download links.
  let decoded: string;
  try {
    decoded = decodeURIComponent(req.path || "");
  } catch {
    next(HttpError.badRequest("Invalid path"));
    return;
  }
  const normalized = posix.normalize(decoded.replace(/\\/g, "/")).replace(/^\/+/, "");
  if (normalized.split("/")[0]?.toLowerCase() === "material-files") {
    next(HttpError.notFound("File not found"));
    return;
  }

  if (first === "receipts") {
    if (!req.user) {
      next(HttpError.unauthorized());
      return;
    }
    if (!isAdmin(req.user.role)) {
      next(HttpError.forbidden());
      return;
    }
    next();
    return;
  }

  if (!req.user) {
    next(HttpError.unauthorized());
    return;
  }

  next();
}
