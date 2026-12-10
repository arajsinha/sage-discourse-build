"""Embed recipe — the candidate/query text builder, ported from
sap_cq_ext/intake/embed_recipe.py + retrieval/pgvector.py. PURE and testable.

This is the single biggest dedup-correctness lever: the 42k corpus was embedded
with this exact recipe, so a candidate must be built identically or cosine distances
(and every threshold) are meaningless. Owning it HERE, in one place, under the bench's
0.999 test, is why /v1/embed lives in C. The actual bge-small call is infra (the
embedder service); this module only builds the exact string to send it.
"""
from __future__ import annotations

MAX_EMBED_CHARS = 2048
BGE_QUERY_PREFIX = "Represent this sentence for searching relevant passages: "


def candidate_text(summary: str, detail: str, action: str) -> str:
    """KU side: join the tripartite insight, drop empties, strip, cap. NO prefix."""
    parts = [summary or "", detail or "", action or ""]
    return "\n\n".join(p for p in parts if p).strip()[:MAX_EMBED_CHARS]


def query_text(query: str) -> str:
    """Query side: prepend the bge query prefix (stored vectors never get it)."""
    return BGE_QUERY_PREFIX + (query or "")
