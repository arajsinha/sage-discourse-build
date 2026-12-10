# C1 Mechanisms contract — draft for the 1–2 Dec freeze

**From:** Aryan (workstream C) · **Date:** 30 Nov 2026 · **Status:** draft, for review

Walking into the contract freeze with a concrete `mechanisms.openapi.yaml` instead of a
blank file. It's grounded in a read of the actual SAGE source (`sap_cq_ext/`,
`mcp/governance.py`, `cq/sdk`) on 30 Nov — every constant is copied from code, not memory.

- Contract draft: `contracts/mechanisms.openapi.yaml` (OpenAPI 3.1, validates, all $refs resolve)
- Constants, with source file for each: `notes/constants-from-source.md`
- The decisions below, in full: `notes/freeze-decisions.md`

## What the service is (and isn't)

**8** stateless compute endpoints, **no database**. The service computes; the plugin (B)
persists and owns the vector index + search. This matches §7 B4 of the plan ("propose runs
gate → distill → embed → neighbours → decide") — B drives the sequence and does every write;
C answers each compute step, including `/embed`.

`/health · /embed · /judge · /intake/gate · /intake/distill · /intake/decide · /edits/classify · /confidence`

**C owns the embed COMPUTE; B owns the vector STORAGE + native HNSW search.** `/v1/embed`
lives in C because the embed recipe is the single biggest dedup-correctness lever — keeping it
in **one place (Python, under the 0.999 bench test)** is what prevents drift; re-implementing it
in Ruby in the plugin and hand-syncing would be the drift risk. B calls `/embed`, stores the
returned vector in a native Discourse table, and runs HNSW there. (Corrects the earlier draft
that dropped `/embed` — see issue #5.)

**The surgery ADDS a separate index, it does NOT replace Discourse AI's.** A full-precision
`vector(384)` HNSW cosine index (`sage_ku_embeddings`, embedded the way CQ did) is added
**alongside** Discourse AI's own index, which stays **untouched** — editing Discourse AI core
would make upstream merges painful (core stays pristine). KUs become native tables off Discourse
posts, and the CQ dependency is removed.

**The embed recipe is also pinned as a shared constant** (`contracts/embed-recipe.md`) so B's
stored vectors and C's bench agree; C's bench verifies it (re-embed 50 KUs, cosine ≥ 0.999).

**Explicit scope call:** evidence-append and supersede-link are **not** C endpoints — they're
DB writes, so they're B's plugin logic. C ships the *formulas* (confidence/evidence weights);
B copies the raw scoring constants from `scoring.values.json` for its write path. Flagging so
nobody expects a stateful intake service from C.

## 7 things to settle at the freeze

The plan's §3 C1 table is a starting proposal; reading the code turned up 7 places where the
proposed shape disagrees with what the code does. My recommended resolution is already encoded
in the draft — flag any you want to change.

| # | Issue | Recommendation (encoded in draft) |
|---|---|---|
| **D1** | `/distill` output: plan says 6 fields `{summary,detail,action,domains,languages,frameworks}`; code returns a 3-field `Insight` only. `domains` is built by the caller as `[*tags,*products]`; `languages/frameworks` are never populated by distill. | `/distill` returns `{insight{summary,detail,action}, detected_products[]}`. Caller builds domains. Drop languages/frameworks. **← most likely to get debated; confirm who owns domain assembly.** |
| **D2** | Two different `effective_confidence` in the code: `governance.py` (freshness+contested, no usage) vs `retrieval/confidence.py` (+usage term, no freshness) → different numbers. | One `/confidence` endpoint, governance shape, with **optional** `usage{accepted,applications,rejected}`; when present, folds the usage term in. Keeps all confidence math in C. |
| **D3** | Plan says "similarity" for judge candidates; pgvector `<=>` is cosine **distance** (lower=closer). | Field is `distance` everywhere. All thresholds are in distance. |
| **D4** | Stateless ⇒ anything the code reads from DB/vectors must arrive in the request. | `neighbours[]` (with distances) in `/decide`; `usage` + unit state in `/confidence`; before/after in `/edits/classify`. Embedding/search are B's (native Discourse), not C. |
| **D5** | `/gate` and `/distill` both ignore `tags` in the code. | Drop `tags` from `/gate`. Keep on `/distill` only as caller-echo for domains. gate note: **fails open** (SAP-relevant on LLM error). |
| **D6** | Gate's detected products aren't typed in the plan. | Typed enum of the 27 products from `sap_gate.py`; weak-only = {IAS, SAP}. |
| **D7** | Is C a pure service or a stateful intake service? | **Pure** (8 endpoints, no persistence). Confirmed with Aryan 30 Nov. |

## Dependencies this unblocks

- **C8** (my mocks, due 2 Dec) — recorded request/response pairs + Prism config, built straight off this file once frozen.
- **B** (Roshan) — plugin tests run against the Prism mock of this contract; no waiting on C's real service.

## Open, not blocking the freeze

- **AI Core creds** (plan risk, High): judge/distill/gate all need them. Until they're in a shared
  secret store (plan says by 2 Dec), those endpoints run against the mock and the tasks are *blocked*, not done.
- Nothing is in the fork yet — A1 (CI + ownership guard) isn't up, so this lands as a PR into
  `contracts/` the moment A1 exists. PRs-only, no commits to main.
