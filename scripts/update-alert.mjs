// Emails the team when the live apps or server need security updates.
// Run daily from cron: node scripts/update-alert.mjs
import "dotenv/config";
import { execFileSync } from "node:child_process";
import fs from "node:fs";
import nodemailer from "nodemailer";

const RECIPIENTS = ["josephbaria89@gmail.com", "jlb@petrosphere.com.ph", "jmm@petrosphere.com.ph"];
const APPS = [
  { name: "Website", dir: process.env.CLIENT_DIR || "/opt/spherex/lms-client" },
  { name: "API", dir: process.env.SERVER_DIR || "/opt/spherex/lms-server" },
];
const STATE = process.env.ALERT_STATE || "/var/lib/spherex/update-alert.json";
const REMIND_AFTER_MS = 7 * 24 * 60 * 60 * 1000;

function run(cmd, args, cwd) {
  try {
    return execFileSync(cmd, args, { cwd, encoding: "utf8", timeout: 120_000, maxBuffer: 32 * 1024 * 1024 });
  } catch (err) {
    // npm audit exits non-zero when it finds vulnerabilities.
    if (err.stdout) return err.stdout;
    throw err;
  }
}

function auditApp(app) {
  const report = JSON.parse(run("npm", ["audit", "--omit=dev", "--json"], app.dir));
  if (report.error || !report.vulnerabilities) throw new Error(`npm audit failed for ${app.name}`);
  const items = [];
  for (const vuln of Object.values(report.vulnerabilities)) {
    if (!["high", "critical"].includes(vuln.severity)) continue;
    for (const via of vuln.via) {
      if (typeof via !== "object" || !["high", "critical"].includes(via.severity)) continue;
      const fix = vuln.fixAvailable
        ? typeof vuln.fixAvailable === "object"
          ? `update ${vuln.fixAvailable.name} to ${vuln.fixAvailable.version}`
          : "run npm audit fix"
        : "no fix released yet";
      items.push({
        id: `${app.name}:${via.url}`,
        text: `[${app.name}] ${via.severity.toUpperCase()} ${via.name}: ${via.title}\n  Fix: ${fix}\n  ${via.url}`,
      });
    }
  }
  return items;
}

function nextPatch() {
  const dir = APPS[0].dir;
  const current = JSON.parse(fs.readFileSync(`${dir}/node_modules/next/package.json`, "utf8")).version;
  const major = current.split(".")[0];
  const versions = JSON.parse(run("npm", ["view", `next@${major}`, "version", "--json"], dir));
  const latest = (Array.isArray(versions) ? versions : [versions]).at(-1);
  if (!latest || latest === current) return [];
  return [{ id: `next:${latest}`, text: `[Website] Next.js ${latest} is available (running ${current}).` }];
}

function serverUpdates() {
  const items = [];
  if (fs.existsSync("/var/run/reboot-required")) {
    items.push({ id: "reboot", text: "[Server] A reboot is needed to finish installing system updates." });
  }
  const pending = run("apt", ["list", "--upgradable"], "/").split("\n").filter((l) => l.includes("-security"));
  if (pending.length > 20) {
    items.push({ id: "apt", text: `[Server] ${pending.length} system security updates are waiting to install.` });
  }
  return items;
}

const found = new Map();
for (const check of [...APPS.map((app) => () => auditApp(app)), nextPatch, serverUpdates]) {
  for (const item of check()) found.set(item.id, item.text);
}

if (process.argv.includes("--baseline")) {
  fs.writeFileSync(STATE, JSON.stringify({ known: [...found.keys()], seen: [], sentAt: Date.now() }));
  console.log(`Baseline saved with ${found.size} known items.`);
  for (const text of found.values()) console.log(text);
  process.exit(0);
}

const state = fs.existsSync(STATE)
  ? JSON.parse(fs.readFileSync(STATE, "utf8"))
  : { known: [], seen: [], sentAt: 0 };
// Items accepted at setup stay quiet; anything new is reported.
const known = state.known.filter((id) => found.has(id));
const open = [...found.keys()].filter((id) => !known.includes(id));
const seen = new Set(state.seen);
const fresh = open.filter((id) => !seen.has(id));
const due = open.length > 0 && Date.now() - state.sentAt > REMIND_AFTER_MS;

if (fresh.length === 0 && !due) {
  fs.writeFileSync(STATE, JSON.stringify({ known, seen: open, sentAt: state.sentAt }));
  console.log("No new updates.");
  process.exit(0);
}

const ids = fresh.length ? fresh : open;
const port = Number(process.env.SMTP_PORT || 587);
const transport = nodemailer.createTransport({
  host: process.env.SMTP_HOST,
  port,
  secure: port === 465,
  auth: { user: process.env.SMTP_USER, pass: process.env.SMTP_PASS },
});
await transport.sendMail({
  from: `"SphereX Server Alerts" <${process.env.SMTP_FROM_EMAIL}>`,
  to: RECIPIENTS.join(", "),
  subject: fresh.length
    ? `SphereX: ${fresh.length} new update${fresh.length === 1 ? "" : "s"} needed`
    : `SphereX: reminder, ${open.length} update${open.length === 1 ? "" : "s"} still pending`,
  text: [
    "The daily update check on spherex.petrosphere.co found these items:",
    "",
    ...ids.map((id) => found.get(id) + "\n"),
    "Please update and redeploy as soon as you can.",
  ].join("\n"),
});
fs.writeFileSync(STATE, JSON.stringify({ known, seen: open, sentAt: Date.now() }));
console.log(`Alert sent for ${ids.length} items.`);
