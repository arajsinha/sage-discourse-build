# C1 constants — copied from SAGE source (not memory)

Per IMPLEMENTATION.md rule: "Copy constants from source, never from memory."
Source root: `SAGE/sap_cq_ext/src/sap_cq_ext/`
Extracted: 2026-11-30.

## Embed recipe (C2 /v1/embed) — `intake/embed_recipe.py`
- `candidate_text = "\n\n".join([title, question, answer])`, empty parts dropped, `.strip()`, capped at **2048 chars**.
- NO `"concept:"` prefix on stored/candidate side. NO bge query prefix on stored side (query prefix is QUERY-side only).
- `MAX_EMBED_CHARS = 2048` (bge-small ~4 chars/token, 512-token budget). Must match `embedder/app.py::_MAX_INPUT_CHARS`.
- Corpus (99.8%) embedded with this exact recipe — dedup is store-vs-store, so candidate MUST match or all thresholds are meaningless.

## Intake config (C4) — `intake/config.py` (IntakeConfig, env `INTAKE_*`)
- `top_k = 8` (neighbour count)
- `dup_max = 0.10`  — cosine DISTANCE <= 0.10 -> near-duplicate (skip/merge)
- `novel_min = 0.30` — cosine DISTANCE >= 0.30 -> clearly novel (create)
- gray band 0.10–0.30 -> LLM judge decides
- `judge_enabled = True` (gray band; if false -> default CREATE)
- `sap_llm_escalation = True`
- `include_pending = False`
- `react_max_steps = 3`
- `llm_timeout_s = 25.0`
- `bump_confirmations = True` (on DUPLICATE, bump existing unit confidence)
- `default_domain = "sap"`
- NOTE: thresholds are bge-small cosine DISTANCE (not similarity). "Calibrated: p5 of NN dist" / "below unrelated-pair cloud ~0.33".

## Judge (C3 /v1/judge) — `retrieval/judge.py`
- `JUDGE_TOP_N = 20` (candidates read in one LLM call)
- Returns **1–5** candidate indices, best first; `FINAL: []` = **abstain** (out-of-scope).
- Parser regex: `FINAL:\s*\[([0-9,\s]*)\]`; keeps valid 0..n-1 indices, max 5.
- Fail-safe: on ANY token/http/parse/timeout error -> return `subset[:5]` (first 5 unjudged).
- Wall-clock cap `JUDGE_WALLCLOCK_TIMEOUT_S = 25` (happy path ~6s). Underlying `_call_orch` retries 5x, urlopen timeout=300, backoff 3*(n+1).
- Model: `AICORE_ORCH_MODEL = "gpt-5-mini"`. Orchestration `/v2/inference/deployments/{dep}/completion`.
- Candidate prompt fields per unit: `summary` (title), `domains[:4]` (tags), `detail[:200]` (Q), `action[:220]` (A).
- Judge system prompt is SAP-specific; returns ONLY `FINAL: [...]`.
- STATELESS NOTE: today takes `candidates: list[KnowledgeUnit]` already in memory — good, candidates arrive in request per C1. Env creds (AICORE_*) read from env — OK.

## Confidence (C5 /v1/confidence) — `retrieval/confidence.py` (ports mcp/governance.py + usage term)
Formula: `effective = clamp01( stored * decay_factor(age) + provenance_bonus(ev_list) + usage_term(agg) )`
- `stored = evidence.confidence` (default 0.5)
- Decay: `HALFLIFE_DAYS=180.0`, `DECAY_FLOOR=0.60`, `GRACE_DAYS=30.0`
  - age<=grace -> 1.0; else `FLOOR + (1-FLOOR)*0.5^((age-grace)/halflife)`
- Provenance: `PROV_BONUS_MAX=0.10`, `PROV_SUBMITTER_K=3.0`, `PROV_ENV_WEIGHT=0.30`
  - s=distinct `by`, e=distinct `env`; `sub=s/(s+K)`, `env=e/(e+K)`; bonus=`MAX*((1-ENV_W)*sub + ENV_W*env)`
- Usage: `USAGE_MAX=0.10`, `USAGE_SCALE=5.0`; `pos=accepted+applications`, `neg=rejected`, `net=pos-neg`; term=`MAX*tanh(net/SCALE)`
- newest_evidence_ts = max of ev[].at, evidence.last_confirmed, evidence.first_observed
- EVIDENCE_KEY = `"cq:evidence"` (list lives in `unit.extensions["cq:evidence"]`)
- STATELESS NOTE: today takes `agg: UsageAggregate` from a repo/DB query. Under no-DB rule, the usage counts (accepted/applications/rejected) MUST arrive in the request body. C1 /v1/confidence already lists `{stored, evidence[], flags[], confirmations, now}` — need to ALSO carry usage (accepted/applications/rejected) or fold into confirmations/flags. FLAG FOR FREEZE.

## Confidence constants from cq/schema/scoring.values.json (per plan, B owns)
- start 0.5, confirm +0.1, flag -0.15, range 0..1  (B copies these; C's confidence math consumes stored + evidence)

## Scoring sign conventions to lock in the contract
- `/judge` and `/intake/decide` candidate/neighbour similarity: SOURCE USES DISTANCE (cosine distance, lower=closer). C1 draft table says "similarity" for /judge — RECONCILE: pin ONE (recommend distance end-to-end to match thresholds). FLAG FOR FREEZE.
