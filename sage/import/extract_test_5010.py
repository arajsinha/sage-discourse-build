#!/usr/bin/env python3
# Read-only expanded extract from live SAGE (sapq) for the 50+10 Discourse test load.
# Pulls via kubectl exec psql (read-only SELECTs). NO email. NEVER writes to SAGE.
#
# Output (/tmp/sage_test_extract/bundle.json):
#   questions_answered[50] : {key,qid,title,body,asker,tags,views,status,accepted_answer_id,asked_at}
#   questions_unanswered[10]: same shape, no KU/answer
#   kus[]  : per answer {ku_id, so_key(question), so_answer_id, is_accepted, author, author_id,
#            score, confidence, confirmations, tier, status, body_markdown, vector, domains, evidence_list}
#   users{} : author_name -> {user_id, reputation, user_type, answer_count, question_count,
#            up_vote_count, down_vote_count, view_count, badges:[{name,type,count}]}   (NO email)
#
# Usage: NS_SAGE=sapq PG_POD=postgres-0 OUT=/tmp/sage_test_extract python3 -I extract_test_5010.py
import json, os, subprocess, sys

NS = os.environ.get("NS_SAGE", "sapq")
POD = os.environ.get("PG_POD", "postgres-0")
OUT = os.environ.get("OUT", "/tmp/sage_test_extract")
os.makedirs(OUT, exist_ok=True)


def psql(sql: str) -> list[str]:
    """Run a read-only SELECT in the SAGE pg pod; return non-empty output lines."""
    cmd = ["kubectl", "exec", "-n", NS, POD, "-c", "postgres", "--",
           "bash", "-c", f'psql -U "$POSTGRES_USER" -d cq -tA -c "{sql}"']
    r = subprocess.run(cmd, capture_output=True, text=True, timeout=120)
    lines = [l for l in r.stdout.splitlines()
             if l.strip() and "memcache" not in l and "Unhandled" not in l]
    return lines


def q1(sql: str) -> str:
    out = psql(sql)
    return out[0] if out else ""


# ── 1. answered questions: those with a KU, 50 of them ──
ans_keys = psql("select distinct gc_question_id from knowledge_units "
                "where gc_question_id is not null order by gc_question_id limit 50")
ans_set = ",".join("'" + k.replace("'", "''") + "'" for k in ans_keys)

# ── 2. unanswered questions: in so_questions, no KU, 10 of them ──
unans_keys = psql("select key from so_questions q where not exists "
                  "(select 1 from knowledge_units k where k.gc_question_id=q.key) "
                  "order by question_id limit 10")
unans_set = ",".join("'" + k.replace("'", "''") + "'" for k in unans_keys)

print(f"answered keys: {len(ans_keys)} | unanswered keys: {len(unans_keys)}", flush=True)

QCOLS = ("json_build_object('key',key,'qid',question_id,'title',title,'body',body,"
         "'asker',asker,'asker_id',(so_json::jsonb->'owner'->>'user_id'),"
         "'tags',tags,'views',view_count,'status',status,"
         "'accepted_answer_id',accepted_answer_id,'asked_at',asked_at)::text")


def fetch_questions(keyset):
    if not keyset:
        return []
    return [json.loads(l) for l in psql(f"select {QCOLS} from so_questions where key in ({keyset})")]


questions_answered = fetch_questions(ans_set)
questions_unanswered = fetch_questions(unans_set)

# ── 3. KUs (answers) for the answered questions ──
kus = []
authors = set()
for l in psql("select json_build_object("
              "'ku_id',id,'so_key',gc_question_id,'tier',tier,'status',status,"
              "'confidence',gc_confidence,'confirmations',gc_confirmations,"
              "'author',gc_created_by,'author_id',gc_author_id,"
              "'score',data->'extensions'->'so:score',"
              "'so_answer_id',data->'extensions'->>'so:answer_id',"
              "'is_accepted',data->'extensions'->'so:is_accepted',"
              "'body_markdown',data->'extensions'->>'so:body_markdown',"
              "'summary',gc_summary,'domains',data->'domains',"
              "'evidence_list',data->'extensions'->'cq:evidence',"
              f"'has_vector',(exists(select 1 from knowledge_unit_vectors v where v.unit_id=k.id)))::text "
              f"from knowledge_units k where gc_question_id in ({ans_set})"):
    r = json.loads(l)
    kus.append(r)
    if r.get("author_id"):
        authors.add(str(r["author_id"]))

# vectors (separate, large) — one call, map ku_id -> vector text
vec_by_ku = {}
for l in psql("select id||chr(9)||v.embedding::text from knowledge_units k "
              f"join knowledge_unit_vectors v on v.unit_id=k.id where gc_question_id in ({ans_set})"):
    kid, _, vtext = l.partition("\t")
    vec_by_ku[kid] = vtext
for k in kus:
    vt = vec_by_ku.get(k["ku_id"])
    k["vector"] = json.loads(vt) if vt and vt.startswith("[") else None

# ── 4. authors by ID (robust; names mismatch ~12% of the time). reputation/badges. NO EMAIL. ──
for q in questions_answered + questions_unanswered:
    if q.get("asker_id"):
        authors.add(str(q["asker_id"]))
author_ids = ",".join(a for a in authors if a and a.isdigit())

users = {}  # keyed by str(user_id)
if author_ids:
    for l in psql("select json_build_object('name',display_name,'user_id',user_id,"
                  "'reputation',reputation,'user_type',user_type,"
                  "'answer_count',answer_count,'question_count',question_count,"
                  "'up_vote_count',up_vote_count,'down_vote_count',down_vote_count,"
                  "'about_me',about_me,'creation_date',creation_date)::text "  # NO email; +bio +join date
                  f"from so_users where user_id in ({author_ids})"):
        u = json.loads(l)
        u["badges"] = []
        u["top_tags"] = []
        users[str(u["user_id"])] = u
    # badges per user
    uid_set = ",".join(str(u["user_id"]) for u in users.values())
    if uid_set:
        for l in psql("select json_build_object('user_id',user_id,'name',name,"
                      f"'type',badge_type,'count',award_count)::text from so_user_badges where user_id in ({uid_set})"):
            b = json.loads(l)
            uid = str(b["user_id"])
            if uid in users:
                users[uid]["badges"].append({"name": b["name"], "type": b["type"], "count": b["count"]})
        # top tags per user (expertise); cap to top 10 by answer_score for display
        for l in psql("select json_build_object('user_id',user_id,'tag',tag_name,"
                      "'answer_score',answer_score,'answer_count',answer_count)::text "
                      f"from so_user_top_tags where user_id in ({uid_set})"):
            t = json.loads(l)
            uid = str(t["user_id"])
            if uid in users:
                users[uid]["top_tags"].append({"tag": t["tag"], "answer_score": t["answer_score"],
                                               "answer_count": t["answer_count"]})
    # keep only the top 10 tags per user, by answer_score
    for u in users.values():
        u["top_tags"] = sorted(u["top_tags"], key=lambda t: t.get("answer_score") or 0, reverse=True)[:10]


bundle = {
    "questions_answered": questions_answered,
    "questions_unanswered": questions_unanswered,
    "kus": kus,
    "users": users,
}
json.dump(bundle, open(f"{OUT}/bundle.json", "w"))
vecs = sum(1 for k in kus if k["vector"])
print(f"bundle: answered_q={len(questions_answered)} unanswered_q={len(questions_unanswered)} "
      f"kus={len(kus)} (with_vector={vecs}) users={len(users)} "
      f"(badges_total={sum(len(u['badges']) for u in users.values())})")
print(f"  -> {OUT}/bundle.json  (NO email pulled)")
