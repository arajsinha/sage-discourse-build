"""C2 verification: prove the mechanics-service embed recipe reproduces the corpus
recipe to cosine >= 0.999 (plan A5/C2 'Done when').

Two independent text builders must agree on the embedding:
  - app/embed.py::candidate_text  (the C service's recipe)
  - the corpus loader recipe       ("\n\n".join([title,question,answer]), strip, cap 2048)
Same bge-small model + same string -> cosine ~1.0. A drift (e.g. a stray prefix, a
different cap, different join) shows up as cosine < 0.999 and fails.

Run AFTER the embedder model is cached locally:
  /tmp/mechvenv/bin/python verify_embed_recipe.py
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from sentence_transformers import SentenceTransformer

# the C service recipe
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "mechanisms"))
from app.embed import candidate_text  # noqa: E402

MODEL = "BAAI/bge-small-en-v1.5"
MAX = 2048

# a handful of representative KU field-sets (summary, detail, action)
SAMPLES = [
    ("Bind XSUAA to a CAP app",
     "A CAP service needs an xsuaa service instance and @sap/xssec to validate JWTs.",
     "Add xsuaa to mta.yaml requires and bind; set cds requires auth kind xsuaa."),
    ("CAP app on Kyma returns 401 calling another service",
     "A 401 between services means identity isn't propagated.",
     "Configure principal propagation: forward the JWT; XSUAA trusts the IAS issuer."),
    ("Empty detail edge case", "", "just an action, no detail"),
    ("", "detail only, no summary or action", ""),
]


def corpus_recipe(summary: str, detail: str, action: str) -> str:
    """The corpus loader's recipe, written out independently of app/embed.py."""
    parts = [summary or "", detail or "", action or ""]
    return "\n\n".join(p for p in parts if p).strip()[:MAX]


def cos(a, b) -> float:
    a = np.asarray(a); b = np.asarray(b)
    return float(a @ b / (np.linalg.norm(a) * np.linalg.norm(b)))


def main() -> int:
    m = SentenceTransformer(MODEL)
    worst = 1.0
    print(f"model={MODEL} dim={m.get_sentence_embedding_dimension()}\n")
    for summary, detail, action in SAMPLES:
        t_service = candidate_text(summary, detail, action)
        t_corpus = corpus_recipe(summary, detail, action)
        assert t_service == t_corpus, f"TEXT MISMATCH:\n  service={t_service!r}\n  corpus={t_corpus!r}"
        v = m.encode([t_service, t_corpus], normalize_embeddings=True)
        c = cos(v[0], v[1])
        worst = min(worst, c)
        tag = "OK " if c >= 0.999 else "FAIL"
        print(f"  [{tag}] cosine={c:.6f}  summary={summary[:40]!r}")
    print(f"\nworst cosine: {worst:.6f}  ->  {'PASS (>=0.999)' if worst >= 0.999 else 'FAIL'}")
    return 0 if worst >= 0.999 else 1


if __name__ == "__main__":
    raise SystemExit(main())
