import crypto from "node:crypto";
import path from "node:path";
import { env } from "../config/env.js";
import { HttpError } from "../utils/httpError.js";
import { getUploadsRoot } from "./org-uploads.js";

export const MATERIAL_FILES_SEGMENT = "material-files";

const PATH_RE =
  /^(materials|reviewers)\/[0-9a-f-]{36}\/[A-Za-z0-9_-]+\.(pdf|doc|docx|ppt|pptx)$/i;

export function parseMaterialPath(value: string): { kind: "materials" | "reviewers"; rel: string } {
  const rel = value.replace(/^\/+/, "");
  const match = PATH_RE.exec(rel);
  if (!match) throw HttpError.badRequest("Unsupported file path or file type");
  return { kind: match[1]!.toLowerCase() as "materials" | "reviewers", rel };
}

export function materialFileOnDisk(rel: string): string {
  return path.join(getUploadsRoot(), MATERIAL_FILES_SEGMENT, ...rel.split("/"));
}

function sign(rel: string, expires: number): string {
  return crypto
    .createHmac("sha256", env.jwt.secret)
    .update(`material-file:${rel}:${expires}`)
    .digest("hex");
}

/** Short-lived download link served through the website's API proxy. */
export function buildMaterialFileUrl(filePath: string): string {
  const { rel } = parseMaterialPath(filePath);
  const expires = Math.floor(Date.now() / 1000) + 300;
  const qs = new URLSearchParams({ path: rel, expires: String(expires), token: sign(rel, expires) });
  return `/api/lms/files/download?${qs.toString()}`;
}

export function verifyMaterialFileToken(rel: string, expires: number, token: string): boolean {
  if (!Number.isFinite(expires) || expires < Math.floor(Date.now() / 1000)) return false;
  const expected = Buffer.from(sign(rel, expires));
  const given = Buffer.from(token);
  return expected.length === given.length && crypto.timingSafeEqual(expected, given);
}
