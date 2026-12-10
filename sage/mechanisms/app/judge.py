"""Judge — ported from sap_cq_ext/retrieval/judge.py, adapted to the stateless
C1 Candidate shape (candidates arrive in the request; map back to kept[{id,rank}]).

Behaviour preserved exactly:
- single LLM call over candidates[:top_n]
- prompt builder: [j] summary | tags: domains[:4] \n Q: detail[:200] \n A: action[:220]
- parse FINAL: [...] -> valid 0..n-1 indices, max 5
- FINAL: [] -> abstain (kept=[], abstained=True)
- ANY token/http/parse/timeout error -> fail-safe: first 5 unjudged (fail_safe=True)
"""
from __future__ import annotations

import asyncio
import logging
import re

from .aicore import call_orch
from .settings import settings

logger = logging.getLogger(__name__)

JUDGE_SYS = (
    "You are a retrieval JUDGE for SAP's internal developer Q&A corpus. You are given a user "
    "question and a numbered list of CANDIDATE Q&A entries (already retrieved by semantic search). "
    "Pick the entries that best answer the user's ACTUAL question and return their numbers, best first. "
    "A downstream coding agent will read what you return.\n"
    "- Return 1-5 candidates as a JSON list of their numbers, e.g. FINAL: [3, 17, 1].\n"
    "- Return FINAL: [] if NONE of the candidates actually answer the question (they merely share words / "
    "are off-topic). Do not force a pick for an out-of-scope question.\n"
    "- Output ONLY the line 'FINAL: [...]' — no explanation (a machine parses it)."
)

FINAL_RE = re.compile(r"FINAL:\s*\[([0-9,\s]*)\]")


def _build_prompt(query: str, candidates: list[dict]) -> str:
    lines = []
    for j, u in enumerate(candidates):
        title = u.get("summary", "")
        tags = ", ".join((u.get("domains") or [])[:4])
        q = (u.get("detail") or "")[:200]
        a = (u.get("action") or "")[:220]
        lines.append(f"[{j}] {title} | tags: {tags}\n    Q: {q}\n    A: {a}")
    return f"USER QUESTION: {query}\n\nCANDIDATES:\n" + "\n".join(lines) + "\n\nReturn: FINAL: [numbers]"


def _parse_final(txt: str, n: int) -> list[int]:
    m = FINAL_RE.search(txt or "")
    if not m:
        return []
    idxs = [int(x) for x in re.findall(r"\d+", m.group(1))]
    return [i for i in idxs if 0 <= i < n][:5]


async def judge(query: str, candidates: list[dict], top_n: int | None = None) -> dict:
    """Return {abstained, fail_safe, kept:[{id,rank}]}. candidates are C1 Candidate dicts."""
    s = settings()
    top_n = s.judge_top_n if top_n is None else top_n
    subset = candidates[:top_n]
    if not subset:
        return {"abstained": True, "fail_safe": False, "kept": []}

    prompt = _build_prompt(query, subset)
    try:
        txt = await asyncio.wait_for(
            asyncio.to_thread(call_orch, prompt, JUDGE_SYS, 0),
            timeout=s.judge_wallclock_timeout_s,
        )
        idxs = _parse_final(txt, len(subset))
        if not idxs:
            # explicit FINAL: [] (or unparseable-but-returned) -> treat as abstain only when
            # the model actually produced a FINAL marker; otherwise fall to fail-safe below.
            if FINAL_RE.search(txt or ""):
                return {"abstained": True, "fail_safe": False, "kept": []}
            raise ValueError("no FINAL marker in judge reply")
        return {
            "abstained": False,
            "fail_safe": False,
            "kept": [{"id": subset[i]["id"], "rank": r} for r, i in enumerate(idxs)],
        }
    except Exception:  # noqa: BLE001 (fail safe — incl TimeoutError; never break retrieval)
        logger.warning("judge failed; returning first-5 unjudged", exc_info=True)
        return {
            "abstained": False,
            "fail_safe": True,
            "kept": [{"id": c["id"], "rank": r} for r, c in enumerate(subset[:5])],
        }
