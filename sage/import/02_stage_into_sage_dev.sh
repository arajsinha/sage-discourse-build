#!/usr/bin/env bash
# SAGE 50-record sample migration — step 2 of 3: STAGE (load into sage-dev DB).
#
# Creates the temporary sage_staging schema in the sage-dev Discourse DB and loads
# the full KU records (data jsonb as-is), vectors (vector(384), copied not
# recomputed), domains and usage_events from step 1's output. This schema is
# TEMPORARY until B1's real sage_* tables exist. Writes ONLY to sage-dev; never SAGE.
#
# Usage:
#   KUBECONFIG=/path OUT=/tmp/sage50 bash sage/import/02_stage_into_sage_dev.sh
set -euo pipefail
OUT="${OUT:-/tmp/sage50}"
NS_DEV="${NS_DEV:-sage-dev}"
PG_POD="${PG_POD:-sage-postgres-0}"

run_sql() { kubectl exec -i -n "$NS_DEV" "$PG_POD" -c postgres -- bash -c 'psql -U discourse -d discourse'; }

echo "create sage_staging schema (idempotent)"
run_sql <<'SQL'
CREATE SCHEMA IF NOT EXISTS sage_staging;
CREATE EXTENSION IF NOT EXISTS vector;
CREATE TABLE IF NOT EXISTS sage_staging.knowledge_units (id text primary key, data jsonb, status text, so_question_key text);
CREATE TABLE IF NOT EXISTS sage_staging.knowledge_unit_vectors (unit_id text primary key, embedding vector(384));
CREATE TABLE IF NOT EXISTS sage_staging.knowledge_unit_domains (unit_id text, domain text);
CREATE TABLE IF NOT EXISTS sage_staging.usage_events (unit_id text, actor text, kind text, at text, result_count int, score float);
SQL

echo "build INSERTs from extract output (idempotent: ON CONFLICT / truncate child tables)"
python3 -I - "$OUT" > "$OUT/staging.sql" <<'PY'
import json,sys
o=sys.argv[1]
def e(s): return "NULL" if s is None else "'"+str(s).replace("'","''")+"'"
out=["BEGIN;","TRUNCATE sage_staging.knowledge_unit_domains, sage_staging.usage_events;"]
for l in open(f"{o}/ku.jsonl"):
    l=l.strip()
    if not l: continue
    r=json.loads(l); d=r["ku"]; kid=d["id"]
    out.append(f"INSERT INTO sage_staging.knowledge_units(id,data,status,so_question_key) VALUES ({e(kid)},{e(json.dumps(d))}::jsonb,{e(r.get('status'))},{e(r.get('so_question_id'))}) ON CONFLICT (id) DO NOTHING;")
    out.append(f"INSERT INTO sage_staging.knowledge_unit_vectors(unit_id,embedding) VALUES ({e(kid)},{e(r['vector'])}::vector) ON CONFLICT (unit_id) DO NOTHING;")
for l in open(f"{o}/dom.txt"):
    l=l.strip()
    if "|" in l:
        u,dm=l.split("|",1); out.append(f"INSERT INTO sage_staging.knowledge_unit_domains(unit_id,domain) VALUES ({e(u)},{e(dm)});")
for l in open(f"{o}/usage.jsonl"):
    l=l.strip()
    if not l: continue
    u=json.loads(l)
    out.append(f"INSERT INTO sage_staging.usage_events(unit_id,actor,kind,at,result_count,score) VALUES ({e(u.get('unit_id'))},{e(u.get('actor'))},{e(u.get('kind'))},{e(u.get('at'))},{u.get('result_count') or 'NULL'},{u.get('score') or 'NULL'});")
out.append("COMMIT;")
print("\n".join(out))
PY

run_sql < "$OUT/staging.sql" | grep -iE "ERROR|ROLLBACK|COMMIT" || true
echo "staged. counts:"
kubectl exec -n "$NS_DEV" "$PG_POD" -c postgres -- bash -c 'psql -U discourse -d discourse -tAc "select '"'"'kus='"'"'||count(*) from sage_staging.knowledge_units union all select '"'"'vectors='"'"'||count(*) from sage_staging.knowledge_unit_vectors"'
