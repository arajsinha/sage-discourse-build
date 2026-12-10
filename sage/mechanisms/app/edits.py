"""Edit classifier (C6) — classify a KU edit as cosmetic or substantive, per field.

NEW code (no SAGE source to port). Two parts:
  - TAG fields (domains/pattern): deterministic rules, no LLM.
      domain added    -> substantive   (widens scope / new applicability)
      domain removed  -> scope-narrow   (narrows scope)
      pattern changed -> metadata       (classification label, not content)
      languages/frameworks changed -> metadata (context tags, not the answer)
  - TEXT fields (summary/detail/action): one gpt-5-mini call judges each changed
    field cosmetic (typo/format/reword, same meaning) vs substantive (meaning changed).
    Fails safe to "substantive" on any LLM error (never silently call a real change cosmetic).

overall = substantive if ANY field is substantive; else cosmetic.
(scope-narrow and metadata are NOT substantive for the overall roll-up — a pure
scope-narrow or metadata-only edit is not a substantive content change.)
"""
from __future__ import annotations

import asyncio
import json
import logging

from .aicore import call_orch
from .settings import settings

logger = logging.getLogger(__name__)

TEXT_FIELDS = ("summary", "detail", "action")
_TEXT_SYS = (
    "You compare the BEFORE and AFTER of a single field of an SAP knowledge entry. "
    "Decide if the change is COSMETIC (typo fix, formatting, rewording with the SAME "
    "technical meaning) or SUBSTANTIVE (the meaning, facts, steps, or solution changed). "
    "Answer with ONLY one word: COSMETIC or SUBSTANTIVE."
)


def _tags(v) -> set:
    return set(v or [])


def classify_tags(before: dict, after: dict) -> dict:
    """Deterministic per-field verdicts for the tag fields. No LLM."""
    out: dict[str, str] = {}
    b_dom, a_dom = _tags(before.get("domains")), _tags(after.get("domains"))
    if a_dom - b_dom:          # any domain added
        out["domains"] = "substantive"
    elif b_dom - a_dom:        # only removals
        out["domains"] = "scope-narrow"
    # (no change -> omitted)

    if (before.get("pattern") or "") != (after.get("pattern") or ""):
        out["pattern"] = "metadata"

    for f in ("languages", "frameworks"):
        if _tags(before.get(f)) != _tags(after.get(f)):
            out[f] = "metadata"
    return out


def _text_prompt(field: str, before: str, after: str) -> str:
    return f"FIELD: {field}\n\nBEFORE:\n{before}\n\nAFTER:\n{after}\n\nCOSMETIC or SUBSTANTIVE?"


async def _classify_text_field(field: str, before: str, after: str) -> str:
    if (before or "") == (after or ""):
        return "cosmetic"  # unchanged (shouldn't be called, but safe)
    s = settings()
    try:
        raw = await asyncio.wait_for(
            asyncio.to_thread(call_orch, _text_prompt(field, before or "", after or ""), _TEXT_SYS, 0),
            timeout=s.judge_wallclock_timeout_s,
        )
        return "cosmetic" if "cosmetic" in (raw or "").strip().lower()[:12] else "substantive"
    except Exception:  # noqa: BLE001 — fail safe: never call a real change cosmetic
        logger.warning("edit text classify failed; defaulting to substantive", exc_info=True)
        return "substantive"


async def classify(before: dict, after: dict) -> dict:
    """Return {overall, per_field}. per_field values: cosmetic|substantive|scope-narrow|metadata."""
    per: dict[str, str] = {}

    # text fields: only those that actually changed get an LLM call
    changed_text = [f for f in TEXT_FIELDS if (before.get(f) or "") != (after.get(f) or "")]
    if changed_text:
        verdicts = await asyncio.gather(
            *[_classify_text_field(f, before.get(f) or "", after.get(f) or "") for f in changed_text]
        )
        per.update(dict(zip(changed_text, verdicts)))

    # tag fields: deterministic
    per.update(classify_tags(before, after))

    overall = "substantive" if "substantive" in per.values() else "cosmetic"
    return {"overall": overall, "per_field": per}
