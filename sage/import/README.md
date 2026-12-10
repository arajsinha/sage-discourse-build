# SAGE → Discourse 50-record sample migration

Loads a 50-knowledge-unit sample from the live SAGE DB into the sage-dev Discourse,
as a stand-in until workstream B's `discourse-sage` plugin (B1) ships the real
`sage_*` tables. Read-only on SAGE; writes only to sage-dev; no emails/PII.

## Pipeline (run in order)

| Step | Script | What it does | Writes to |
|------|--------|--------------|-----------|
| 1 | `01_extract_from_sage.sh` | read-only SELECTs: 50 KUs + vectors, linked SO questions, askers (names only), domains, usage_events | `$OUT/*.jsonl` (local, **not committed**) |
| 2 | `02_stage_into_sage_dev.sh` | create `sage_staging` schema; load full records (data jsonb, vector(384) copied) | sage-dev DB |
| 2b | `02b_transform_bundle.py` | reshape extract → `discourse.json` (users, tags, SO topics, KU topics) | `$OUT/discourse.json` (**not committed**) |
| 3 | `03_load_discourse_content.rb` | Rails runner: staged users, tags, SO topics, KU topics (custom field `sage_ku_id`) via Discourse APIs | sage-dev Discourse |

## Run

```bash
export KUBECONFIG=/path/to/kyma-kubeconfig
export OUT=/tmp/sage50

bash sage/import/01_extract_from_sage.sh
bash sage/import/02_stage_into_sage_dev.sh
python3 -I sage/import/02b_transform_bundle.py

# step 3 runs inside the web pod:
kubectl -n sage-dev cp "$OUT/discourse.json" <web-pod>:/tmp/discourse.json -c discourse
kubectl -n sage-dev cp sage/import/03_load_discourse_content.rb <web-pod>:/tmp/load.rb -c discourse
kubectl -n sage-dev exec <web-pod> -c discourse -- \
  env RAILS_ENV=production SAGE_SAMPLE_JSON=/tmp/discourse.json bin/rails runner /tmp/load.rb
```

## Guarantees
- **Read-only on SAGE** (SELECT only; never writes to sapq/postgres-0).
- **No emails**: staged users get username+name only (`<username>@staged.invalid`).
- **Idempotent**: re-running skips existing KUs/topics (by `sage_ku_id` / `so_key`)
  and uses `ON CONFLICT DO NOTHING` for staging rows.
- **Vectors copied, not recomputed** (vector(384), bit-identical to SAGE).
- **Temporary**: `sage_staging` is dropped once B1's real `sage_knowledge_units` /
  `sage_ku_embeddings` tables exist; loader rewires to those.

## Never commit the extract output
`$OUT/*` holds real KU content + SO display names — gitignored (`.gitignore` here).
