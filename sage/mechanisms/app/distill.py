"""Distill — ported from sap_cq_ext/intake/distill.py. One gpt-5-mini call maps a raw
{question, answer} into the tripartite Insight {summary, detail, action}. Also echoes
detected_products (from the gate) so the caller builds domains = tags + products.lower().
"""
from __future__ import annotations

import asyncio
import json
import logging

from .aicore import call_orch
from .gate import detect
from .settings import settings

logger = logging.getLogger(__name__)

SUMMARY_MAX = 500
DETAIL_MAX = 8000
ACTION_MAX = 2000

_DISTILL_SYS = (
    "You convert a raw SAP developer Q&A into a compact structured insight for a "
    "knowledge base. Return ONLY a single-line minified JSON object with EXACTLY "
    "these keys:\n"
    '  "summary": a concise one-line title of the problem (like a Stack Overflow title),\n'
    '  "detail":  the problem/question context, plain text, HTML stripped,\n'
    '  "action":  the solution/answer, plain text, keep code/config, HTML stripped.\n'
    "No markdown fences, no prose outside the JSON. Preserve technical accuracy; do "
    "not invent facts not present in the input."
)


def _build_prompt(question: str, answer: str) -> str:
    return f"QUESTION:\n{question}\n\nANSWER:\n{answer}\n\nReturn the JSON object."


def _coerce(v: object) -> str:
    return v if isinstance(v, str) else ""


def _extract_json(raw: str) -> dict:
    s = (raw or "").strip()
    if s.startswith("```"):
        s = s.strip("`")
        if s[:4].lower() == "json":
            s = s[4:]
    a, b = s.find("{"), s.rfind("}")
    if a == -1 or b == -1 or b <= a:
        raise ValueError("no JSON object in distill reply")
    return json.loads(s[a : b + 1])


def _build_insight(question: str, answer: str, raw: str) -> dict:
    try:
        obj = _extract_json(raw)
    except Exception as exc:  # noqa: BLE001
        logger.warning("distill JSON parse failed (%s); falling back to raw", exc)
        obj = {}
    summary = _coerce(obj.get("summary")).strip()[:SUMMARY_MAX] or (question or "(no title)").strip()[:SUMMARY_MAX]
    detail = _coerce(obj.get("detail")).strip()[:DETAIL_MAX] or (question or summary).strip()[:DETAIL_MAX]
    action = _coerce(obj.get("action")).strip()[:ACTION_MAX] or (answer or "(no answer text)").strip()[:ACTION_MAX]
    return {"summary": summary or "(no title)", "detail": detail or summary, "action": action}


async def distill(question: str, answer: str) -> dict:
    """Return {insight:{summary,detail,action}, detected_products[]}."""
    s = settings()
    raw = await asyncio.wait_for(
        asyncio.to_thread(call_orch, _build_prompt(question, answer), _DISTILL_SYS, 0),
        timeout=s.judge_wallclock_timeout_s,
    )
    insight = _build_insight(question, answer, raw)
    products = sorted(detect(f"{question}\n\n{answer}"))
    return {"insight": insight, "detected_products": products}
