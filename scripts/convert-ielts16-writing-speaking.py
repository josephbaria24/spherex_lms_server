"""Archive current Writing/Speaking seeds and convert IELTS 16 DOCX → new seeds."""
from __future__ import annotations

import json
import re
import shutil
from pathlib import Path

from docx import Document

ROOT = Path(__file__).resolve().parents[1]
CLIENT = ROOT.parent / "lms-client"
DOCX = ROOT / "src/db/imports/IELTS_16_Academic_Writing_and_Speaking_Tests (1).docx"
ARCHIVE = ROOT / "src/db/archive/pre-ielts16-writing-speaking"
IMG_DIR = CLIENT / "public/ielts-academic/writing-ielts16"


def archive_current() -> None:
    ARCHIVE.mkdir(parents=True, exist_ok=True)
    for name in [
        "ielts-writing-mock-1-seed.json",
        "ielts-writing-mock-2-seed.json",
        "ielts-writing-mock-3-seed.json",
        "ielts-writing-mock-4-seed.json",
        "ielts-writing-mock-5-seed.json",
        "ielts-speaking-mocks-seed.json",
    ]:
        src = ROOT / "src/db" / name
        if src.exists():
            shutil.copy2(src, ARCHIVE / name)
            print("archived", name)

    # Snapshot paper UI files (copy, do not delete)
    papers = CLIENT / "components/ielts"
    for name in [
        "writing-mock-1-paper.tsx",
        "writing-mock-2-paper.tsx",
        "writing-mock-3-paper.tsx",
        "writing-mock-4-paper.tsx",
        "writing-mock-5-paper.tsx",
        "speaking-mock-paper.tsx",
    ]:
        src = papers / name
        if src.exists():
            shutil.copy2(src, ARCHIVE / name)
            print("archived UI", name)

    (ARCHIVE / "README.md").write_text(
        "# Pre–IELTS 16 Writing & Speaking archive\n\n"
        "Copied from live seeds/UI before replacing with Cambridge IELTS 16 Academic Tests 1–4.\n"
        "Do not delete these files — they are the archived originals.\n",
        encoding="utf-8",
    )


def extract_images(doc: Document) -> list[str]:
    IMG_DIR.mkdir(parents=True, exist_ok=True)
    paths: list[str] = []
    i = 0
    for rel in doc.part.rels.values():
        if "image" not in rel.reltype:
            continue
        i += 1
        out = IMG_DIR / f"task1-test{i}.png"
        out.write_bytes(rel.target_part.blob)
        paths.append(f"/ielts-academic/writing-ielts16/task1-test{i}.png")
        print("image", out.name, len(rel.target_part.blob))
    return paths


def section_slice(paras: list[str], start_pat: str, end_pat: str | None = None) -> list[str]:
    start = None
    for i, t in enumerate(paras):
        if re.match(start_pat, t):
            start = i
            break
    if start is None:
        return []
    end = len(paras)
    if end_pat:
        for j in range(start + 1, len(paras)):
            if re.match(end_pat, paras[j]):
                end = j
                break
    return paras[start:end]


def parse_speaking(lines: list[str]) -> dict[str, list[str]]:
    body = [
        ln
        for ln in lines
        if not re.match(r"^Test \d+\s+\|\s+Speaking", ln) and not ln.startswith("Cambridge IELTS")
    ]
    parts: dict[str, list[str]] = {"part1": [], "part2": [], "part3": []}
    mode: str | None = None
    for ln in body:
        if ln == "Part 1":
            mode = "part1"
            continue
        if ln == "Part 2":
            mode = "part2"
            continue
        if ln == "Part 3":
            mode = "part3"
            continue
        if mode:
            parts[mode].append(ln)
    return parts


def writing_prompt_task1(lines: list[str], img_web: str) -> str:
    content = [
        ln
        for ln in lines
        if not re.match(r"^Test \d+", ln) and not ln.startswith("Cambridge IELTS")
    ]
    return "Writing Task 1.\n" + "\n".join(content) + f"\n\n[Chart/diagram: {img_web}]"


def writing_prompt_task2(lines: list[str]) -> str:
    content = [
        ln
        for ln in lines
        if not re.match(r"^Test \d+", ln) and not ln.startswith("Cambridge IELTS")
    ]
    return "Writing Task 2.\n" + "\n".join(content)


def speaking_prompts(parts: dict[str, list[str]]) -> tuple[str, str, str]:
    return (
        "Part 1.\n" + "\n".join(parts["part1"]) + "\n\nRecord at least 60 seconds.",
        "Part 2.\n" + "\n".join(parts["part2"]) + "\n\nRecord at least 60 seconds.",
        "Part 3.\n" + "\n".join(parts["part3"]) + "\n\nRecord at least 60 seconds.",
    )


def main() -> None:
    archive_current()
    doc = Document(str(DOCX))
    img_paths = extract_images(doc)
    if len(img_paths) < 4:
        raise SystemExit(f"Expected 4 Task 1 images, got {len(img_paths)}")

    paras = [p.text.strip() for p in doc.paragraphs if p.text.strip()]
    speaking_quizzes = []

    for n in range(1, 5):
        t1 = section_slice(paras, rf"^Test {n}\s+\|\s+Writing Task 1", rf"^Test {n}\s+\|\s+Writing Task 2")
        t2 = section_slice(paras, rf"^Test {n}\s+\|\s+Writing Task 2", rf"^Test {n}\s+\|\s+Speaking")
        sp_idxs = [i for i, t in enumerate(paras) if re.match(rf"^Test {n}\s+\|\s+Speaking", t)]
        next_test = next(
            (i for i, t in enumerate(paras) if re.match(rf"^Test {n + 1}\s+\|", t)),
            len(paras),
        )
        sp = paras[sp_idxs[0] : next_test] if sp_idxs else []
        img_web = img_paths[n - 1]

        wseed = {
            "source": f"IELTS_16_Academic_Writing_and_Speaking_Tests.docx (Test {n})",
            "quiz": {
                "group_subject": "Writing",
                "title": f"IELTS Writing — Mock Test {n}",
                "description": (
                    f"Cambridge IELTS 16 Academic Writing Test {n}. 60 minutes. "
                    "Task 1 at least 150 words, Task 2 at least 250 words. "
                    "Length is checked; this is not an examiner band."
                ),
                "exam_type": "IELTS",
                "category": "Writing - Mock Test",
                "passing_score": 100,
                "time_limit_seconds": 3600,
                "passage_html": None,
                "audio_url": None,
                "questions": [
                    {
                        "prompt": writing_prompt_task1(t1, img_web),
                        "question_type": "written_response",
                        "options": [],
                        "correct_option_id": "150",
                    },
                    {
                        "prompt": writing_prompt_task2(t2),
                        "question_type": "written_response",
                        "options": [],
                        "correct_option_id": "250",
                    },
                ],
            },
        }
        out = ROOT / f"src/db/ielts-writing-mock-{n}-seed.json"
        out.write_text(json.dumps(wseed, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        print("wrote", out.name)

        sp_parts = parse_speaking(sp)
        (ARCHIVE / f"speaking-test-{n}-structure.json").write_text(
            json.dumps(sp_parts, indent=2, ensure_ascii=False) + "\n",
            encoding="utf-8",
        )
        p1, p2, p3 = speaking_prompts(sp_parts)
        speaking_quizzes.append(
            {
                "group_subject": "Speaking",
                "title": f"IELTS Speaking — Mock Test {n}",
                "description": (
                    f"Cambridge IELTS 16 Academic Speaking Test {n}. 15 minutes. "
                    "Parts 1, 2, and 3. Each recording must be at least 60 seconds. "
                    "Length is checked; this is not an examiner band."
                ),
                "exam_type": "IELTS",
                "category": "Speaking - Mock Test",
                "passing_score": 100,
                "time_limit_seconds": 900,
                "passage_html": None,
                "audio_url": None,
                "questions": [
                    {"prompt": p1, "question_type": "audio_response", "options": [], "correct_option_id": "60"},
                    {"prompt": p2, "question_type": "audio_response", "options": [], "correct_option_id": "60"},
                    {"prompt": p3, "question_type": "audio_response", "options": [], "correct_option_id": "60"},
                ],
            }
        )

    speaking_seed = {
        "source": "IELTS_16_Academic_Writing_and_Speaking_Tests.docx (Tests 1–4)",
        "quizzes": speaking_quizzes,
    }
    (ROOT / "src/db/ielts-speaking-mocks-seed.json").write_text(
        json.dumps(speaking_seed, indent=2, ensure_ascii=False) + "\n",
        encoding="utf-8",
    )
    print("wrote speaking seed", len(speaking_quizzes))

    # Writing mock 5 → archived title (content preserved from archive copy)
    m5_arch = ARCHIVE / "ielts-writing-mock-5-seed.json"
    if m5_arch.exists():
        data = json.loads(m5_arch.read_text(encoding="utf-8"))
        data["source"] = (data.get("source") or "") + " [ARCHIVED — replaced by IELTS 16 Tests 1–4]"
        data["quiz"]["title"] = "IELTS Writing — Mock Test 5 (Archived)"
        data["quiz"]["category"] = "Writing - Mock Test (Archived)"
        data["quiz"]["is_published"] = False
        (ROOT / "src/db/ielts-writing-mock-5-seed.json").write_text(
            json.dumps(data, indent=2, ensure_ascii=False) + "\n",
            encoding="utf-8",
        )
        print("rewrote writing mock 5 as archived title")

    # Append archived speaking mock 5 into a side file (not seeded by default)
    sp_arch = ARCHIVE / "ielts-speaking-mocks-seed.json"
    if sp_arch.exists():
        old = json.loads(sp_arch.read_text(encoding="utf-8"))
        m5 = next((q for q in old.get("quizzes", []) if "Mock Test 5" in q.get("title", "")), None)
        if m5:
            m5 = dict(m5)
            m5["title"] = "IELTS Speaking — Mock Test 5 (Archived)"
            m5["category"] = "Speaking - Mock Test (Archived)"
            (ARCHIVE / "ielts-speaking-mock-5-archived.json").write_text(
                json.dumps({"source": "archived from pre-ielts16", "quiz": m5}, indent=2, ensure_ascii=False)
                + "\n",
                encoding="utf-8",
            )
            print("saved speaking mock 5 archived side file")

    print("done")


if __name__ == "__main__":
    main()
