# SAGE-on-Discourse — decisions log

Per IMPLEMENTATION.md §5: every decision the plan doesn't cover goes here with its
date, workstream and reason. Append-only.

---

## 2026-12-01 · Contract C1 — freeze PENDING (not frozen); issue #5 open

**Workstream:** C (Aryan) · **Status:** NOT frozen. An earlier C PR (#4) stamped v1.0.0
prematurely — that was reverted. Abhishek's review (PR #3, issue #5) raised a blocking
design item that changes the contract, so C1 is back to **draft (v1.1.0-draft)** pending
the three-way freeze call.

**Resolved from Abhishek's review:**
- **`/v1/embed` RESTORED in C** (issue #5 point 1). The earlier draft dropped it and made
  embedding B's job; that was wrong. C owns the embed COMPUTE (the recipe, in one place,
  Python, under the 0.999 bench test — the dedup-correctness lever); B owns the vector
  STORAGE + native HNSW search. "Native to Discourse" = native index/search, NOT native
  compute. Matches plan B3/B4/C2 + the §1 diagram. Back to **8 endpoints**.
- **"Replace Discourse AI's index" → "add alongside"** (issue #5 point 2). The surgery ADDS
  a separate `sage_ku_embeddings` vector(384) index; Discourse AI's own index stays
  **untouched** (core pristine → upstream merges stay easy). Wording fixed in cover-note +
  embed-recipe.md.
- Text corrections from PR #3 accepted (product count 25 not 27; 7→8 endpoints after /embed
  restore; link paths; D7 attribution → confirm with Roshan/Abhishek at freeze).

**Still open for the freeze call (all three):** ratify /embed-in-C, D1–D7 (Abhishek concurs
with C's recs), and set up A1 (CODEOWNERS on contracts/ + branch protection) so no one can
self-merge contracts/ again.

**The 7 decisions (D1–D7):** as previously drafted; Abhishek's review concurs with all.
D1 (distill returns 3-field insight, not 6) still the one most likely to need B's input.
`/edits/classify` stays v0/unstable until C6 lands.

---

## 2026-12-01 · A1 core guard: self-merge allowed, PR review not required

**Workstream:** A (Abhishek) · **Reverses:** IMPLEMENTATION.md §3 ("a contract
changes only through a pull request that all three approve").

**Decision:** The hard gate on `main` is the core-change guard
(`.github/workflows/sage-ownership-guard.yml`): no PR may change Discourse core,
measured as a diff against the pinned upstream commit `sage/UPSTREAM`. PR reviews
via `.github/CODEOWNERS` are **informational** (auto-request reviewers), **not
required**; self-merging is permitted.

**Why (as directed 2026-12-01):** keep upstream upgrades a clean merge; rely on
the core guard rather than mandatory multi-approval.

**Trade-off recorded for the record:** this removes the required-approval gate on
`contracts/` whose absence let PRs #1, #2, #4 self-merge unreviewed on 1 Dec. With
branch protection still OFF and review not required, the core guard is the only
automated gate on `main`; a maintainer can merge past a failing check unless
branch protection sets `enforce_admins`. Revisit if contract churn needs the
3-approval gate back (would be a new DECISIONS entry).
