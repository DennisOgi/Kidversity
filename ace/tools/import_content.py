#!/usr/bin/env python3
"""Build an idempotent SQL import of an ACE content package.

    python ace/tools/import_content.py ACE_A_Level_Integration_Starter --out build/ace_import.sql

The package is validated first with its own tools/validate_import.py. The
output is one SQL statement that upserts sources, syllabus profiles, topics,
routes, channels, resources, lessons, questions and server-only answer keys,
and records an immutable snapshot per lesson/question version.

Rules enforced in the generated SQL:
* Stable IDs are preserved; re-running updates rows instead of duplicating.
* A record whose content changed without a content_version bump is refused
  (the snapshot hash for that id+version must not change).
* Answer keys go only to private.question_keys. Learners never read them.
* Review status is imported as-is (all starter content is draft).

Optional: --pilot-school "Oxbridge (pilot)" creates that school in staging
mode with all four channels and prints its join code at the end of the SQL
(as a NOTICE). Re-running keeps the existing school and code.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import subprocess
import sys
from pathlib import Path

PRIVATE_FIELDS = ("answer_markdown", "worked_solution", "rubric", "numeric_answer", "grading", "correct_option")


def load(pkg: Path, name: str):
    return json.loads((pkg / "data" / name).read_text(encoding="utf-8"))


def digest(record: dict) -> str:
    return hashlib.sha256(json.dumps(record, sort_keys=True, ensure_ascii=False).encode()).hexdigest()


def is_v2(pkg: Path) -> bool:
    """Content load v2026.12+: topics split into subtopics, one question file
    keyed by 'question'/'answer', several channels per question."""
    return "subtopics" in load(pkg, "curriculum.json")


def validate(pkg: Path) -> None:
    tool = pkg / "tools" / "validate_import.py"
    if not tool.exists():
        sys.exit(f"Missing validator: {tool}")
    if is_v2(pkg):
        # The v2 validator imports its sibling tools/ace_api.py (read before
        # use: standard library only, reads the package's JSON). -E -s keep
        # the environment and user site-packages out; the script's own folder
        # stays on the path so that sibling import works.
        cmd, ok = [sys.executable, "-E", "-s", str(tool)], "PASS:"
    else:
        # -I: isolated mode, so nothing in the package folder is imported implicitly.
        cmd, ok = [sys.executable, "-I", str(tool)], '"validation": "passed"'
    result = subprocess.run(cmd, cwd=pkg, capture_output=True, text=True, encoding="utf-8")
    if result.returncode != 0 or ok not in result.stdout:
        sys.exit("Package validation failed:\n" + result.stdout + result.stderr)
    print("validator:", result.stdout.strip().splitlines()[0], file=sys.stderr)


# v2 adapter ---------------------------------------------------------------------
#
# The v2 package names its own channels, topics and profiles. ACE already has
# those (from the starter package), so the adapter maps onto them instead of
# creating parallel copies:
#   channels  math-as -> as-mathematics, physics-a2 -> a2-physics, ...
#   topics    M1.1 -> 9709-1.1, P07 -> 9702-7, P26/P27 -> practical topics
# A question in both the AS and A2 Mathematics channels (Papers 4 and 5) is
# stored once, in the AS channel: A2 classes reach it through their AS
# prerequisites, so shared items are not counted twice.
# Each lesson's worked example is also in the package as variant 1 of its
# family. Those records are left out: they would hand students a question
# whose full solution is on the lesson page.

PROFILE_BY_CODE = {"9709": "cie-9709-2026-2027", "9702": "cie-9702-2025-2027"}
PRACTICAL_TOPICS = {"P26": "9702-practical-3", "P27": "9702-practical-5"}


def v2_channel(ids: list[str]) -> str:
    first = sorted(ids, key=lambda c: (not c.endswith("-as"), c))[0]
    subject, stage = first.split("-")
    return f"{stage}-{'mathematics' if subject == 'math' else 'physics'}"


def v2_topic(topic: dict) -> str:
    if topic["id"] in PRACTICAL_TOPICS:
        return PRACTICAL_TOPICS[topic["id"]]
    ref = topic["syllabus_ref"]
    return f"{topic['syllabus_code']}-{int(ref) if topic['syllabus_code'] == '9702' else ref}"


def v2_version(text: str) -> int:
    """'2026.12.1' -> 20261201: an int that grows with each release."""
    y, m, n = (int(x) for x in str(text).split("."))
    if not (1 <= m <= 12 and 0 <= n < 100):
        sys.exit(f"Unexpected content_version: {text}")
    return y * 10000 + m * 100 + n


def v2_status(status: str) -> str:
    return status if status in {"draft", "technical_check", "subject_review", "approved", "published", "archived"} else "draft"


def build_v2(pkg: Path, pilot_school: str | None) -> tuple[str, dict]:
    manifest = load(pkg, "manifest.json")
    curriculum = load(pkg, "curriculum.json")
    lessons = load(pkg, "lessons.json")
    questions = load(pkg, "questions_private.json")
    topics = {t["id"]: t for t in curriculum["topics"]}
    subjects = {"Mathematics": "9709", "Physics": "9702"}

    subtopic_rows = []
    for i, s in enumerate(curriculum["subtopics"]):
        subtopic_rows.append({
            "id": s["id"], "topic_id": v2_topic(topics[s["topic_id"]]), "title": s["title"],
            "paper_components": [str(p) for p in s.get("papers", [])], "sort_order": i,
        })

    lesson_of: dict[str, str] = {}
    question_order: dict[str, int] = {}
    out_lessons = []
    per_channel: dict[str, int] = {}
    for lesson in lessons:
        channel = v2_channel(lesson["channel_ids"])
        topic = topics[lesson["topic_id"]]
        n = per_channel.get(channel, 0)
        per_channel[channel] = n + 1
        example = lesson.get("worked_example") or {}
        for i, qid in enumerate(lesson.get("question_ids", [])):
            lesson_of[qid] = lesson["id"]
            question_order[qid] = i
        out_lessons.append({
            "id": lesson["id"], "channel_id": channel,
            "profile_id": PROFILE_BY_CODE[topic["syllabus_code"]],
            "topic_id": v2_topic(topic), "subtopic_id": lesson["subtopic_id"],
            "stage": channel.split("-")[0].upper(), "title": lesson["title"], "minutes": None,
            "objectives": [lesson["learning_objective"]] if lesson.get("learning_objective") else [],
            "prerequisites": [], "explanation_markdown": lesson.get("explanation", ""),
            "worked_example": {
                "prompt": example.get("question", ""),
                "steps": [s for s in str(example.get("solution", "")).split("\n") if s.strip()],
                "answer": example.get("answer"),
            } if example else None,
            "common_errors": [], "exit_check": None,
            "provenance": "ACE original (content load " + str(manifest.get("version")) + ")",
            "official_endorsement": False, "alignment_status": None,
            "content_version": v2_version(lesson["content_version"]),
            "review_status": v2_status(lesson.get("review_status", "draft")),
            "reviewer": None, "reviewed_on": None, "sort_order": n,
            "snapshot_hash": digest(lesson),
        })

    out_questions = []
    skipped = 0
    for q in questions:
        if q["id"] not in lesson_of:
            skipped += 1  # the lesson's worked example; see the note above
            continue
        channel = v2_channel(q["channel_ids"])
        mc = q["format"] == "multiple_choice"
        letters = [chr(65 + i) for i in range(len(q.get("options") or []))]
        correct = letters[q["correct_option"]] if mc else None
        out_questions.append({
            "id": q["id"], "lesson_id": lesson_of[q["id"]], "channel_id": channel,
            "profile_id": PROFILE_BY_CODE[subjects[q["subject"]]],
            "topic_id": v2_topic(topics[q["topic_id"]]), "subtopic_id": q["subtopic_id"],
            "stage": channel.split("-")[0].upper(),
            "kind": "multiple_choice" if mc else "constructed_response",
            "prompt_markdown": q["question"],
            "parts": [{"label": "a", "prompt_markdown": None, "marks": q["marks"]}],
            "options": [{"label": l, "text": t} for l, t in zip(letters, q["options"])] if mc else None,
            "max_marks": q["marks"], "answer_unit": None, "difficulty": q.get("difficulty"),
            "provenance": q.get("source") or "ACE original", "is_past_paper": False,
            "exam_mode_response": None if mc else "written_worked_response",
            "workings_required_for_exam_mode": not mc,
            "content_version": v2_version(q["content_version"]),
            "review_status": v2_status(q.get("review_status", "draft")),
            "reviewer": None, "reviewed_on": None,
            "sort_order": question_order[q["id"]],
            "paper": str(q["paper"]), "family_id": q.get("family_id"), "variant": q.get("variant"),
            "key": {
                "answer_markdown": f"{correct}. {q['answer']}" if mc else q["answer"],
                "worked_solution": [s for s in str(q.get("worked_solution", "")).split("\n") if s.strip()],
                "rubric": [{"criterion": g["criterion"], "marks": g["mark"]} for g in q.get("marking_guidance", [])],
                "numeric_answer": None,
                "correct_option": correct,
                "grading": "option_auto" if mc else "teacher_marked",
            },
            "snapshot_hash": digest(q),
        })

    payload = {
        "package": "ACE content load", "version": str(manifest.get("version", "unknown")),
        "sources": [], "profiles": [], "topics": [], "routes": [], "channels": [], "resources": [],
        "subtopics": subtopic_rows, "lessons": out_lessons, "questions": out_questions,
        "pilot_school": pilot_school,
    }
    body = json.dumps(payload, ensure_ascii=False)
    if "$pkg$" in body:
        sys.exit("Package text contains the SQL quote marker $pkg$; refusing.")
    counts = {k: len(v) for k, v in payload.items() if isinstance(v, list)}
    counts["worked_examples_left_out"] = skipped
    return SQL_V2.replace("__PAYLOAD__", body), counts


def build(pkg: Path, pilot_school: str | None) -> tuple[str, dict]:
    if is_v2(pkg):
        return build_v2(pkg, pilot_school)
    manifest = load(pkg, "manifest.json")
    sources = load(pkg, "sources.json")
    curriculum = load(pkg, "curriculum.json")
    channels = load(pkg, "channels.json")
    resources = load(pkg, "resource_catalogue.json")
    lessons = load(pkg, "lessons.json")
    questions = load(pkg, "questions_private.json")
    questions = questions if isinstance(questions, list) else questions["questions"]

    lesson_order: dict[str, int] = {}
    question_order: dict[str, int] = {}
    per_channel: dict[str, int] = {}
    for lesson in lessons:
        n = per_channel.get(lesson["channel_id"], 0)
        lesson_order[lesson["id"]] = n
        per_channel[lesson["channel_id"]] = n + 1
        for i, qid in enumerate(lesson.get("question_ids", [])):
            question_order[qid] = i

    out_lessons = []
    for lesson in lessons:
        out_lessons.append({**lesson, "sort_order": lesson_order[lesson["id"]], "snapshot_hash": digest(lesson)})

    out_questions = []
    for q in questions:
        numeric = q.get("numeric_answer")
        public = {k: v for k, v in q.items() if k not in PRIVATE_FIELDS}
        out_questions.append({
            **public,
            "sort_order": question_order.get(q["id"], 0),
            "answer_unit": numeric.get("unit") if numeric else None,
            # Starter items are single-part; the brief requires part mapping.
            "parts": q.get("parts") or [{"label": "a", "prompt_markdown": None, "marks": q["max_marks"]}],
            "key": {k: q.get(k) for k in PRIVATE_FIELDS},
            "snapshot_hash": digest(q),
        })

    channel_rows = [{**c, "sort_order": i} for i, c in enumerate(channels)]
    topic_rows = [{**t, "sort_order": i} for i, t in enumerate(curriculum["topics"])]

    payload = {
        "package": manifest.get("package", "unknown"),
        "version": manifest.get("version", "unknown"),
        "sources": sources,
        "profiles": curriculum["profiles"],
        "topics": topic_rows,
        "routes": curriculum["routes"],
        "channels": channel_rows,
        "resources": resources,
        "lessons": out_lessons,
        "questions": out_questions,
        "pilot_school": pilot_school,
    }
    body = json.dumps(payload, ensure_ascii=False)
    if "$pkg$" in body:
        sys.exit("Package text contains the SQL quote marker $pkg$; refusing.")
    counts = {k: len(v) for k, v in payload.items() if isinstance(v, list)}
    return SQL.replace("__PAYLOAD__", body), counts


# The import logic lives in the database as private.ace_import_package
# (migration 20261126100200_ace_import_function.sql); this file only carries data.
SQL = (
    "-- Generated by ace/tools/import_content.py. Idempotent; safe to re-run.\n"
    "SELECT private.ace_import_package($pkg$__PAYLOAD__$pkg$::jsonb);\n"
)
# v2 packages also carry subtopics, papers and question families
# (migration 20261207120000_ace_subtopics.sql).
SQL_V2 = SQL.replace("private.ace_import_package(", "private.ace_import_package_v2(")


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("package", type=Path, help="Extracted content package folder")
    ap.add_argument("--out", type=Path, required=True, help="Where to write the SQL")
    ap.add_argument("--pilot-school", help="Create/keep a staging-mode school with every channel")
    ap.add_argument("--chunk-dir", type=Path, help="Also write the import as smaller pieces here")
    args = ap.parse_args()

    pkg = args.package.resolve()
    validate(pkg)
    sql, counts = build(pkg, args.pilot_school)
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(sql, encoding="utf-8")
    print(f"wrote {args.out} ({len(sql)} bytes): {counts}", file=sys.stderr)
    if args.chunk_dir:
        write_chunks(sql, args.chunk_dir)


def write_chunks(sql: str, out_dir: Path) -> None:
    """Split one import into smaller idempotent pieces (for tools with a
    request-size limit): reference data, topics, then one per lesson."""
    head, rest = sql.split("$pkg$", 1)
    body, tail = rest.split("$pkg$", 1)
    payload = json.loads(body)
    empty = {k: [] for k, v in payload.items() if isinstance(v, list)}
    base = {k: v for k, v in payload.items() if not isinstance(v, list)}
    pieces = [("00_reference", {**empty, **base, **{k: payload[k] for k in
              ("sources", "profiles", "routes", "channels", "resources")}}),
              ("01_topics", {**empty, **base, "pilot_school": None, "topics": payload["topics"],
                             "subtopics": payload.get("subtopics", [])})]
    for i, lesson in enumerate(payload["lessons"], start=2):
        qs = [q for q in payload["questions"] if q.get("lesson_id") == lesson["id"]]
        pieces.append((f"{i:02d}_{lesson['id']}", {**empty, **base, "pilot_school": None,
                                                    "lessons": [lesson], "questions": qs}))
    loose = [q for q in payload["questions"] if q.get("lesson_id") not in {l["id"] for l in payload["lessons"]}]
    if loose:
        pieces.append((f"{len(pieces):02d}_loose_questions", {**empty, **base, "pilot_school": None, "questions": loose}))
    out_dir.mkdir(parents=True, exist_ok=True)
    for name, part in pieces:
        text = head + "$pkg$" + json.dumps(part, ensure_ascii=False) + "$pkg$" + tail
        (out_dir / f"{name}.sql").write_text(text, encoding="utf-8")
        print(f"  {name}.sql {len(text)} bytes", file=sys.stderr)


if __name__ == "__main__":
    main()
