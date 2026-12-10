# Embed recipe — SHARED, FROZEN constant (not an endpoint)

**Owner of the value:** copied from CQ source `sap_cq_ext/intake/embed_recipe.py` +
`retrieval/pgvector.py` (2026-11-30). **Consumers:** C (owns the embed compute — the
`/v1/embed` endpoint and this recipe, under the 0.999 bench test) and B (stores the
returned vectors and runs the native Discourse HNSW index/search). The "surgery" ADDS a
separate full-precision `vector(384)` HNSW cosine index **alongside** Discourse AI's own
index, which stays **untouched** (editing Discourse AI core would make upstream merges
painful — core stays pristine).

Why this is a shared constant and not a C endpoint: embedding is now **native to Discourse**
(workstream B owns the index and the embed call). But the recipe is the single biggest
dedup-correctness lever — the 42k corpus was embedded this exact way. If B's native embedding
diverges by even the query prefix, every cosine distance shifts and every threshold
(dup_max 0.10, novel_min 0.30) and recall@5 silently breaks. So the recipe is pinned here,
in `contracts/`, and both sides follow it. Changing it = re-embedding the whole corpus.

## Model
- `bge-small-en-v1.5` (same revision as SAGE/embedder/). Output **384 dims**, cosine.
- HNSW index: pgvector, cosine distance operator `<=>` (lower = closer). NOT Hamming, NOT binary-quantized.

## Stored side (KUs, corpus, candidates) — NO prefix
```
text = "\n\n".join([summary, detail, action])   # drop empty parts
text = text.strip()[:2048]                        # MAX_EMBED_CHARS = 2048
vector = embed(text)                              # bge-small, 384-dim
```
- Join is tripartite insight: `summary`, then `detail`, then `action`, blank-line separated.
- Empty parts dropped before joining.
- `.strip()`, then hard cap **2048 chars** (≈512 tokens at ~4 chars/token — the model's budget).
- **NO** `"concept:"` prefix (that string in index/config.json is a label only).
- **NO** query prefix on the stored side.
- Verified against the corpus build script `OKF Stack Overflow/embed_bundle.py:75-79`.

## Query side — WITH prefix
```
qtext = "Represent this sentence for searching relevant passages: " + query
qvec  = embed(qtext)
```
- `BGE_QUERY_PREFIX = "Represent this sentence for searching relevant passages: "`
- Applied to the QUERY only. Stored vectors never get it.

## Serialization (pgvector text form)
- `"[f1,f2,...]"` float list (serialize_pgvector).

## Verification gate (C bench — plan A5 / C2 "Done when")
- Re-embed 50 sample KUs with this recipe; cosine to the stored/native vector must be **≥ 0.999**.
- If it isn't, B's native embedding has drifted from the recipe — stop, don't load.

## Dedup bands that depend on this recipe (cosine DISTANCE)
- `dup_max = 0.10`  (≤ → near-duplicate)
- `novel_min = 0.30` (≥ → novel)
- gray band 0.10–0.30 → judge
These numbers are only meaningful if candidate and corpus share this exact recipe.
