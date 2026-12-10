# C1 contract — review note (pre-freeze, 2026-12-01)

**Reviewer:** Abhishek · **Scope:** C1 draft (`mechanisms.openapi.yaml`, `mechanisms.mock.yaml`,
fixtures, C1-*.md) merged via PRs #1 and #2.

The work is sound: it reads the real SAGE source, every constant traces to a file, and the
C/B split is clean — C computes, B persists and owns embedding/search. Approving at the freeze
after the items below.

## Corrections applied in this PR (text-only, no shape change)

All verified against source (`~/projects/SAGE/sap_cq_ext/src/sap_cq_ext/intake/sap_gate.py`)
or against the YAML itself:

1. **Product count 27 → 25.** The OpenAPI enum lists exactly 25 products; `sap_gate.py`
   `PRODUCTS` has 25 keys. Both "27" mentions (cover note D6, freeze-decisions D6) were prose
   miscounts. The enum itself was correct and is unchanged.
2. **Endpoint count 8 → 7.** D7 said "8 endpoints"; there are 7 paths in the OpenAPI
   (`/health /judge /intake/gate /intake/distill /intake/decide /edits/classify /confidence`).
3. **`notes/…` → `contracts/…`.** Cover-note links pointed at `notes/`; files live at
   `contracts/C1-constants-from-source.md` and `contracts/C1-freeze-decisions.md`.
4. **D7 attribution.** "Confirmed with Aryan" (Aryan confirming with himself) → "Confirm with
   Roshan/Abhishek at freeze." This is a cross-workstream scope decision; it needs B and A.

## NOT changed here — raised as a GitHub issue for the three of us

- **`/v1/embed` ownership.** The draft drops `/embed` and makes embedding B's job. This
  conflicts with the plan (tasks B3, B4, C2 call `/embed`; the architecture diagram has
  mechanisms calling the embedder). The draft's own note argues the embed recipe is the top
  dedup-correctness lever and must be byte-identical — which argues *for* keeping it in Python
  under the 0.999 test, not for B re-implementing it in Ruby. Design decision, not a typo.
- **"Replace Discourse AI's index" wording.** Cover note says "replace Discourse AI's
  1024-dim binary/Hamming index." The plan keeps Discourse AI untouched and adds a separate
  `sage_ku_embeddings` table. Editing Discourse AI would make upstream merges painful. Reword
  to "add a separate full-precision index alongside Discourse AI's."

## Process

Both C1 PRs were self-merged. Plan §3 requires all three approvals for `contracts/` changes.
Fix is task A1 (CODEOWNERS on `contracts/` + branch protection on main) — set up at the freeze
so this can't recur.

## Operational notes (fold into plan, not blocking)

- Judge wallclock is 25s (freeze-decisions L88). B's HTTP timeout to `/judge` must exceed it.
- `/gate` fails open — SAP-relevant on LLM error (D5). Safe only while new KUs still wait in
  Discourse's review queue before going live. That queue must stay.
- The 7 open decisions (D1–D7): reviewer concurs with Aryan's recommendations on all.
- Fixture checker needs a newer `jsonschema` than the review machine had — pin the version in
  the repo so anyone can run it.
