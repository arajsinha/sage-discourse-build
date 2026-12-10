# C8 — Mechanisms mock (Prism) for workstream B

Lets B build `plugins/discourse-sage` against the C1 contract with **no live AI Core**.
Two ways to use it:

## 1. Schema mock (Prism, dynamic) — validates B's requests, returns schema-shaped data
```
npx @stoplight/prism-cli mock contracts/mechanisms.openapi.yaml --port 8090
```
Prism serves every endpoint, validates incoming requests against the contract, and returns
example responses. Good for "does my request conform" and wiring.

## 2. Recorded fixtures (deterministic) — the 22 pairs in fixtures/mechanisms/
Each file is one endpoint; each case has `request` + exact `response`. These are the
**ground-truth examples** — the confidence numbers are computed from the real formula
(governance.py), the decide bands from the real thresholds (dup_max 0.10 / novel_min 0.30),
the judge abstain/fail-safe from judge.py. Use them:
- as Prism response examples (reference by `name`),
- as the 20 recorded pairs C1 owes B (IMPLEMENTATION.md §3),
- as C's own golden tests when the real service is built (C3–C6): feed `request`, assert `response`.

## Coverage (22 pairs, 7 endpoints)
| endpoint | cases |
|---|---|
| /judge | keeps-3, abstains (out-of-scope), fail-safe fallback |
| /intake/gate | strong product, non-SAP rejected, weak-only escalates |
| /intake/distill | basic (no product), SAP product (products echoed) |
| /intake/decide | near_dup, novel, gray→dup, gray→create, supersede-forces-create, no-neighbours |
| /confidence | fresh, aging+usage, stale+contested+neg-usage, no-evidence (floor) |
| /edits/classify | cosmetic, substantive action, tag-rules |
| /health | ok + versions |

## Validation
`notes/validate_fixtures.py` checks every fixture request+response against the contract
schemas. Run it in CI (C8 "Done when: B's suite runs against them"). Currently: 22/22 pass, 0 errors.

## Note on the LLM endpoints
/judge, /gate, /distill, /decide(gray) call AI Core in the real service. The fixtures record
ONE plausible outcome each — they are contract-shape examples, not a claim the live LLM will
return exactly this. B's tests should assert on SHAPE + the deterministic fields (bands,
abstain flag, fail_safe), not on exact LLM wording.
