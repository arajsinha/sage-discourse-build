"""Decide — ported from sap_cq_ext/intake/decide.py, adapted to the stateless C1
shape (neighbours arrive in the request as Candidate dicts with a distance).

Band from nearest distance (dup_max 0.10 / novel_min 0.30). near_dup -> duplicate;
novel -> create; gray -> one judge call (default create on any trouble). supersedes
set -> forced create, dedup skipped.
"""
from __future__ import annotations

import asyncio
import json
import logging
import re

from .aicore import call_orch
from .settings import settings

logger = logging.getLogger(__name__)

DUP_MAX = 0.10
NOVEL_MIN = 0.30

_JUDGE_SYS = (
    "You are the INTAKE JUDGE for an SAP developer knowledge base. You are given a "
    "NEW candidate Q&A and a numbered list of the closest EXISTING entries (nearest "
    "first). Decide what to do with the candidate.\n"
    "Return ONLY one line: FINAL: {json} where json has:\n"
    '  "action": one of "duplicate" | "create" | "reject" | "unsure"\n'
    '  "index":  (only for "duplicate") the number of the existing entry it duplicates\n'
    "Rules:\n"
    '- "duplicate" ONLY if an existing entry already answers the SAME question with the '
    "same solution. A near-restatement with NO new information.\n"
    '- "create" if the candidate adds ANY new information, covers a different angle, or '
    "no existing entry truly answers it. WHEN IN DOUBT, choose create — growing the KB "
    "is the goal.\n"
    '- "reject" ONLY if the candidate is not SAP-related or is content-free.\n'
    '- "unsure" only if you genuinely cannot tell without reading the full entries.\n'
    "Output ONLY the FINAL line, nothing else."
)
_FINAL_RE = re.compile(r"FINAL:\s*(\{.*\})", re.DOTALL)


def classify_band(distance: float | None) -> str:
    if distance is None:
        return "novel"
    if distance <= DUP_MAX:
        return "near_dup"
    if distance >= NOVEL_MIN:
        return "novel"
    return "gray"


def _build_judge_prompt(draft: dict, neighbours: list[dict]) -> str:
    lines = []
    for j, u in enumerate(neighbours):
        lines.append(
            f"[{j}] (dist={u.get('distance', 0):.3f}) {u.get('summary','')} | "
            f"tags: {', '.join((u.get('domains') or [])[:4])}\n"
            f"    Q: {(u.get('detail') or '')[:200]}\n    A: {(u.get('action') or '')[:220]}"
        )
    return (
        f"NEW CANDIDATE:\n  Q: {draft.get('summary','')}\n     {(draft.get('detail') or '')[:300]}\n"
        f"  A: {(draft.get('action') or '')[:400]}\n\nEXISTING ENTRIES (nearest first):\n"
        + "\n".join(lines)
        + "\n\nReturn: FINAL: {json}"
    )


def _parse_judge(raw: str, n: int) -> dict:
    m = _FINAL_RE.search(raw or "")
    if not m:
        return {"action": "create", "index": None}
    try:
        obj = json.loads(m.group(1))
    except Exception:  # noqa: BLE001
        return {"action": "create", "index": None}
    action = str(obj.get("action", "create")).lower()
    if action not in ("duplicate", "create", "reject", "unsure"):
        action = "create"
    idx = obj.get("index")
    try:
        idx = int(idx)
    except (TypeError, ValueError):
        idx = None
    if action == "duplicate" and not (idx is not None and 0 <= idx < n):
        action = "create"  # duplicate without a valid index -> create
        idx = None
    return {"action": action, "index": idx}


async def decide(draft: dict, neighbours: list[dict], supersedes: str | None = None) -> dict:
    """Return the DecideResponse dict."""
    nearest = neighbours[0]["distance"] if neighbours else None

    if supersedes:
        return {"action": "create", "band": "n/a", "duplicate_of": None,
                "distance": nearest, "judge_used": False, "react_steps": 0,
                "reason": "supersede: dedup skipped"}

    band = classify_band(nearest)
    if band == "near_dup":
        return {"action": "duplicate", "band": band, "duplicate_of": neighbours[0]["id"],
                "distance": nearest, "judge_used": False, "react_steps": 0, "reason": None}
    if band == "novel":
        return {"action": "create", "band": band, "duplicate_of": None,
                "distance": nearest, "judge_used": False, "react_steps": 0, "reason": None}

    # gray -> one judge call; default create on any trouble
    s = settings()
    try:
        raw = await asyncio.wait_for(
            asyncio.to_thread(call_orch, _build_judge_prompt(draft, neighbours), _JUDGE_SYS, 0),
            timeout=s.judge_wallclock_timeout_s,
        )
        verdict = _parse_judge(raw, len(neighbours))
    except Exception:  # noqa: BLE001
        logger.warning("intake judge failed; defaulting to create", exc_info=True)
        verdict = {"action": "create", "index": None}

    act = verdict["action"]
    if act == "duplicate":
        return {"action": "duplicate", "band": band, "duplicate_of": neighbours[verdict["index"]]["id"],
                "distance": nearest, "judge_used": True, "react_steps": 0, "reason": None}
    if act == "reject":
        return {"action": "rejected_non_sap", "band": band, "duplicate_of": None,
                "distance": nearest, "judge_used": True, "react_steps": 0, "reason": "judge: not SAP / content-free"}
    # create or unsure -> create (bias to grow KB)
    return {"action": "create", "band": band, "duplicate_of": None,
            "distance": nearest, "judge_used": True, "react_steps": 0, "reason": None}
