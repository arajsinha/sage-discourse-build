#!/usr/bin/env python3
# Reshape step-1's raw SAGE extract into the Discourse load bundle (discourse.json).
# Consumed by 04_load_discourse_content.rb (native content) and 05_load_ku_extension.rb
# (the sage_knowledge_units backfill).
#
# Q&A shape: question -> topic, KU -> reply post in that topic. So each KU carries its
# so_key (which question) + is_accepted (mark solved) + the full field set the extension
# table needs (tier, confidence, evidence, vector, extensions, ...).
#
# HTML -> Markdown via the vendored htmlmd (stdlib-only; preserves code/lists/links) —
# NOT the old regex strip that flattened everything. Run with -I.
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))  # find vendored htmlmd next to this file
from htmlmd import html_to_markdown, to_plain_text  # vendored from SAGE soimport

o = os.environ.get("SAGE_EXTRACT_DIR", "/tmp/sage_extract")
TITLE_MAX = 250
SUMMARY_MAX = 500
DETAIL_MAX = 8000
ACTION_MAX = 2000


def _read_jsonl(name):
    p = f"{o}/{name}"
    if not os.path.exists(p):
        return []
    out = []
    for line in open(p):
        line = line.strip()
        if line:
            out.append(json.loads(line))
    return out


# --- users ---
users, name2id = [], {}
for u in _read_jsonl("users.jsonl"):
    users.append({"name": u["display_name"], "so_user_id": u.get("user_id")})
    name2id[u["display_name"]] = u.get("user_id")

# --- questions -> topics ---
topics, tags, qkey2qid = [], set(), {}
for q in _read_jsonl("q.jsonl"):
    try:
        tl = json.loads(q.get("tags") or "[]")
    except Exception:
        tl = []
    tags.update(tl)
    qkey2qid[q["key"]] = q["qid"]
    topics.append({
        "so_key": q["key"],
        "so_qid": q["qid"],
        "title": (to_plain_text(q.get("title")) or "(untitled)")[:TITLE_MAX],
        "raw": html_to_markdown(q.get("body")) or "(imported from Stack Overflow)",
        "asker": q.get("asker"),
        "tags": tl,
        "accepted_answer_id": q.get("accepted_answer_id"),
    })

# --- KUs -> reply posts (+ full fields for the extension table) ---
# map question so_key -> its accepted SO answer id (for deriving is_accepted)
accepted_by_qkey = {t["so_key"]: str(t.get("accepted_answer_id")) if t.get("accepted_answer_id") else None
                    for t in topics}

kus = []
for r in _read_jsonl("ku.jsonl"):
    d = r["ku"]
    ins = d.get("insight", {}) or {}
    ctx = d.get("context", {}) or {}
    ev = d.get("evidence", {}) or {}
    ext = d.get("extensions", {}) or {}
    so_key = r.get("so_question_id")
    so_answer_id = ext.get("so:answer_id")              # answer id lives in extensions
    is_accepted = (so_answer_id is not None
                   and str(so_answer_id) == (accepted_by_qkey.get(so_key) or object()))
    # vector arrives as a pgvector STRING "[..]"; parse to a list of floats
    vec = r.get("vector")
    if isinstance(vec, str) and vec.strip().startswith("["):
        try:
            vec = json.loads(vec)
        except Exception:
            vec = None
    kus.append({
        # link + structure
        "ku_id": d["id"],
        "so_key": so_key,                               # which question this answers
        "so_answer_id": so_answer_id,
        "is_accepted": bool(is_accepted),               # -> mark discourse-solved
        # tripartite (markdown bodies; summary is plain one-line)
        "summary": (to_plain_text(ins.get("summary")) or "KU")[:SUMMARY_MAX],
        "detail": html_to_markdown(ins.get("detail"))[:DETAIL_MAX],
        "action": html_to_markdown(ins.get("action"))[:ACTION_MAX],
        # fields for sage_knowledge_units (extension table)
        "version": d.get("version", 1),
        "tier": d.get("tier", "local"),                 # cq storage tier -> scope_tier
        "status": r.get("status", "active"),            # status is on the record, not d
        "domains": d.get("domains") or [],
        "languages": ctx.get("languages") or [],
        "frameworks": ctx.get("frameworks") or [],
        "pattern": ctx.get("pattern") or "",
        "confidence": ev.get("confidence", 0.5),
        "confirmations": ev.get("confirmations", 1),
        "first_observed": ev.get("first_observed"),
        "last_confirmed": ev.get("last_confirmed"),
        "created_by": d.get("created_by", ""),
        "superseded_by": d.get("superseded_by"),
        "evidence_list": ext.get("cq:evidence") or [],  # -> sage_knowledge_units.evidence_list
        "extensions": ext,
        # SO signals (from extensions) for the extension table
        "so_id": ext.get("so:question_id"),
        "so_score": ext.get("so:score"),
        "so_views": ext.get("so:views"),
        "so_accepted": bool(is_accepted),
        "vector": vec,                                  # 384-dim list, copied not recomputed
    })

out = {"users": users, "tags": sorted(tags), "topics": topics, "kus": kus}
dest = f"{o}/discourse.json"
json.dump(out, open(dest, "w"))
print(f"bundle: users={len(users)} tags={len(tags)} questions={len(topics)} kus={len(kus)}")
accepted = sum(1 for k in kus if k["is_accepted"])
orphans = sum(1 for k in kus if not k["so_key"])
with_vec = sum(1 for k in kus if k["vector"])
print(f"  accepted KUs={accepted} | orphan KUs (no question)={orphans} | KUs with vector={with_vec}/{len(kus)}")
print(f"  -> {dest}")
