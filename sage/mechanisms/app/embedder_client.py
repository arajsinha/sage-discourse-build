"""Embedder client — calls the bge-small embedder service (SAGE/embedder/app.py)
and applies the C-owned recipe. Lets /v1/embed turn text into 384-dim vectors.

The embedder is a PLAIN encoder (no prefix, L2-normalized, 384-dim); the recipe
(join/cap for KUs, query-prefix for queries) is applied HERE in C, per embed-recipe.md.
Service URL from SAGE_EMBEDDER_URL (C5 runtime, default :18080). The embedder's
/predict contract: {"inputs":[...]} -> {"results":[{"embeddings":[{"embedding":[...]}]}]}.
"""
from __future__ import annotations

import os

import httpx

from .embed import candidate_text, query_text

EMBEDDER_URL = os.environ.get("SAGE_EMBEDDER_URL", "http://localhost:18080").rstrip("/")
_TIMEOUT = float(os.environ.get("SAGE_EMBED_TIMEOUT_S", "30"))


def _predict(texts: list[str]) -> list[list[float]]:
    """POST /predict; return one vector per input, in order."""
    r = httpx.post(f"{EMBEDDER_URL}/predict", json={"inputs": texts}, timeout=_TIMEOUT)
    r.raise_for_status()
    d = r.json()
    embs = d["results"][0]["embeddings"]
    return [e["embedding"] for e in embs]


def _text_for(item: dict) -> str:
    """Build the exact string to embed from an embed request item (recipe-correct)."""
    if item.get("kind") == "query":
        return query_text(item.get("text", ""))
    ku = item.get("ku") or {}
    return candidate_text(ku.get("summary", ""), ku.get("detail", ""), ku.get("action", ""))


def embed_one(item: dict) -> list[float]:
    return _predict([_text_for(item)])[0]


def embed_batch(items: list[dict]) -> list[list[float]]:
    return _predict([_text_for(it) for it in items])
