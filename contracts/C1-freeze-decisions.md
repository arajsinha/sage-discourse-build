# C1 freeze decisions — things to settle 1–2 Dec (grounded in source, 2026-11-30)

The plan's C1 table (IMPLEMENTATION.md §3) is a *starting proposal*. Reading the
actual SAGE source turned up 7 places where the proposed shape disagrees with what
the code does. Each needs a decision at the freeze. Recommendation given for each.

Canonical field names (from `cq/sdk/python/src/cq/models.py`):
- `Insight` = {summary(≤500), detail(≤8000), action(≤2000)} — ONLY these three.
- `KnowledgeUnit` = {id `^ku_[0-9a-f]{32}$`, version, domains[1..16], insight, context,
  evidence, tier(local|private|public), created_by, superseded_by, extensions, flags[]}
- `Context` = {languages[], frameworks[], pattern}
- `Evidence` = {confidence=0.5, confirmations=1, first_observed, last_confirmed}
- `Flag` = {reason(stale|incorrect|duplicate), timestamp, detail, duplicate_of}

---

## D1. /distill output is 3 fields, not 6  ⚠️ biggest shape change
Plan says: out `{summary, detail, action, domains, languages, frameworks}`.
Source: `distill.build_insight` returns a cq `Insight` = ONLY `{summary, detail, action}`.
`domains` built by SERVICE = `[*tags, *detected_products.lower()]` (fallback `["sap"]`).
`languages/frameworks` live on `Context`, NOT produced by distill at all today.
RECOMMEND: `/distill` returns `{summary, detail, action}`. Add `detected_products[]` to
the response (gate already computed them) so the caller can build `domains` without a
second call. Drop `languages/frameworks` from `/distill`, or make them optional "" —
nothing populates them today. DECISION NEEDED: who owns domain assembly — service or plugin(B)?

## D2. Two effective_confidence functions return different numbers
- `mcp/governance.py`: stored*decay + prov_bonus; ADDS freshness + contested; NO usage.
  Output {effective_confidence, freshness, age_days, decay_factor, provenance_bonus,
  verification{distinct_submitters,distinct_envs,tier_counts,total}, contested, contested_detail}.
- `retrieval/confidence.py`: stored*decay + prov_bonus + USAGE_TERM; NO freshness/contested.
  usage_term = 0.10*tanh((accepted+applications-rejected)/5.0).
Plan's /v1/confidence points at the governance shape.
RECOMMEND: `/v1/confidence` returns the governance shape (freshness+contested — that's
the user-facing panel, B7). For retrieval RANKING, either (a) add optional `usage`
{accepted,applications,rejected} to the SAME endpoint and return an extra
`ranking_confidence`, or (b) accept that B computes ranking inline. DECISION: one endpoint
with usage, or keep ranking math in the plugin? (Leaning (a): keep all confidence math in C.)

## D3. Distance vs similarity — pin DISTANCE
Source is unambiguous: pgvector `<=>` = COSINE DISTANCE, lower=closer, ORDER BY asc.
Plan C1 table says "similarity" for /judge candidates. 
RECOMMEND: every candidate/neighbour field is `distance: float` (cosine distance). All
thresholds (dup_max 0.10, novel_min 0.30) are in distance. Freeze the word "distance".

## D4. Stateless: usage counts + current-unit state must enter via request
No-DB rule means these DB reads become request inputs:
- /intake/decide: `neighbours[]` (already an arg) — each {id, summary, detail, action, domains, distance}.
- /confidence ranking variant: `usage{accepted,applications,rejected}` in body (today from UsageAggregate/DB).
- /edits/classify: before/after field dicts (already stateless by design).
- Evidence/supersede: if exposed as compute endpoints, caller passes current unit state,
  service returns patched payload; PLUGIN(B) persists. BUT — see D7: these may not be C's endpoints at all.

## D5. gate & distill ignore `tags`
Plan lists `{text, tags}` for /gate and `{question, answer, tags}` for /distill.
Source: gate consumes only `text` (builds raw=q+\n\n+a upstream); distill consumes only q+a.
`tags` only matters later, in SERVICE domain assembly (D1).
RECOMMEND: drop `tags` from /gate. Keep `tags` on /distill ONLY if /distill also returns
domains (D1) — otherwise drop it too. gate output reason literal today = "no SAP product detected".
NOTE: gate fails OPEN — llm_is_sap returns True on error/timeout (bias to accept).

## D6. detected_products enum (25) — from intake/sap_gate.py PRODUCTS
BTP, CAP, ABAP, LeanIX, S/4HANA, HANA, Fiori, UI5, Datasphere, Integration Suite, Build,
Gateway, IAS, XSUAA, SuccessFactors, Ariba, Concur, SAC, Kyma, Cloud Foundry, Joule,
AI Core, Cloud SDK, Hyperspace, SAP. WEAK_PRODUCTS={IAS, SAP} (don't count alone).
Put this enum in the contract so gate output is typed.

## D7. SCOPE: does C own /intake (full) or just the PURE steps?
services/intake.py orchestration is heavily DB-coupled (propose/approve/confirm/update/
link_supersede — all writes). The CLEAN stateless split (matches plan's C1 table):
  C owns the PURE compute endpoints: /judge, /intake/gate, /intake/distill,
    /intake/decide, /edits/classify, /confidence, /health. (Embedding + HNSW search are
    NATIVE to Discourse = B; the embed recipe is a shared frozen constant, see contracts/embed-recipe.md.)
  B's plugin owns the ORCHESTRATION (call gate->distill->embed->decide, then persist) +
    all DB writes (propose/approve/confirm/evidence/supersede).
This matches IMPLEMENTATION.md §7 B4 ("propose runs gate -> distill -> embed -> nearest
neighbours -> decide") — B drives, C computes each step. 
=> Evidence/supersede are NOT C1 endpoints; they're B plugin logic using scoring constants.
   C's /confidence just needs stored+evidence[]+flags+confirmations(+usage) to return the number.
CONFIRM with Roshan/Abhishek: C1 = 8 pure endpoints, no persistence. (This is what the plan says; flag it explicitly so nobody expects a stateful intake service from C.)

---

## Constants to hard-code in contract (literal, from source)
- Embed: join "\n\n", cap 2048 chars, no prefix (stored); QUERY prefix =
  "Represent this sentence for searching relevant passages: "
- Dedup bands (cosine distance): dup_max 0.10, novel_min 0.30, top_k 8, react_max_steps 3
- Judge: JUDGE_TOP_N 20, return 1–5 or [] abstain, fail-safe subset[:5], wallclock 25s, gpt-5-mini
- Confidence decay: halflife 180, floor 0.60, grace 30; fresh≤90, stale≥365
- Provenance: bonus_max 0.10, submitter_k 3.0, env_weight 0.30
- Usage: max 0.10, scale 5.0
- Evidence weights: tested 0.15, applied 0.10, reasoned 0.05; tiers tested|applied|reasoned (NOT unverified)
- Scoring: initial 0.5, confirm +0.1, flag -0.15, floor 0, ceiling 1
- Judge candidate prompt truncations: summary full, domains[:4], detail[:200], action[:220]
