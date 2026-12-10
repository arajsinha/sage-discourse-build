#!/usr/bin/env bash
# SAGE 50-record sample migration — step 1 of 3: EXTRACT (read-only from SAGE).
#
# Reads 50 KUs + linked SO questions, askers, domains, usage_events from the live
# SAGE DB (sapq/postgres-0, db=cq) using read-only SELECTs via kubectl exec, and
# writes JSONL/txt files to an output dir. NEVER writes to SAGE. No emails pulled.
#
# Usage:
#   KUBECONFIG=/path/to/kubeconfig OUT=/tmp/sage50 bash sage/import/01_extract_from_sage.sh
#
# Requires: kubectl with access to the sapq namespace. Output files contain KU
# content + SO display names (NO emails) — do NOT commit them.
set -euo pipefail
OUT="${OUT:-/tmp/sage50}"
NS_SAGE="${NS_SAGE:-sapq}"
PG_POD="${PG_POD:-postgres-0}"
mkdir -p "$OUT"

psql_ro() { kubectl exec -n "$NS_SAGE" "$PG_POD" -c postgres -- bash -c "psql -U \"\$POSTGRES_USER\" -d cq -tAc \"$1\""; }

echo "1/5 extract 50 KUs (oldest by created_at, with vector + SO link)"
psql_ro "select json_build_object('ku',k.data,'status',k.status,'so_question_id',k.gc_question_id,'vector',v.embedding::text)::text \
from knowledge_units k join knowledge_unit_vectors v on v.unit_id=k.id \
where k.gc_question_id is not null order by k.created_at limit 50" > "$OUT/ku.jsonl"

echo "2/5 distinct SO question keys + KU ids"
python3 -I - "$OUT" <<'PY'
import json,sys
o=sys.argv[1]
qk=set(); ids=[]
for l in open(f"{o}/ku.jsonl"):
    l=l.strip()
    if not l: continue
    r=json.loads(l); ids.append(r["ku"]["id"])
    if r.get("so_question_id"): qk.add(str(r["so_question_id"]))
open(f"{o}/qkeys.txt","w").write(",".join("'"+k+"'" for k in sorted(qk)))
open(f"{o}/kuids.txt","w").write(",".join("'"+i+"'" for i in ids))
PY

QK="$(cat "$OUT/qkeys.txt")"; KI="$(cat "$OUT/kuids.txt")"

echo "3/5 linked SO questions (asker = display name only)"
psql_ro "select json_build_object('key',key,'qid',question_id,'title',title,'body',body,'asker',asker,'tags',tags,'accepted_answer_id',accepted_answer_id,'asked_at',asked_at,'so_json',so_json)::text from so_questions where key in ($QK)" > "$OUT/q.jsonl"

echo "4/5 askers (username + display name only, NO email)"
python3 -I - "$OUT" <<'PY'
import json,sys
o=sys.argv[1]; a=set()
for l in open(f"{o}/q.jsonl"):
    l=l.strip()
    if l:
        v=json.loads(l).get("asker")
        if v: a.add(str(v))
open(f"{o}/askers.txt","w").write(",".join("'"+x.replace("'","''")+"'" for x in sorted(a)))
PY
AK="$(cat "$OUT/askers.txt")"
psql_ro "select json_build_object('display_name',display_name,'user_id',user_id)::text from so_users where display_name in ($AK)" > "$OUT/users.jsonl"

echo "5/5 domains + usage_events"
psql_ro "select unit_id||'|'||domain from knowledge_unit_domains where unit_id in ($KI)" > "$OUT/dom.txt"
psql_ro "select json_build_object('unit_id',unit_id,'actor',actor,'kind',kind,'at',at,'result_count',result_count,'score',score)::text from usage_events where unit_id in ($KI) limit 50" > "$OUT/usage.jsonl"

echo "done: $(wc -l < "$OUT/ku.jsonl") KUs, $(wc -l < "$OUT/q.jsonl") questions, $(wc -l < "$OUT/users.jsonl") askers -> $OUT"
