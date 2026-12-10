"""SAP-relevance gate — ported from sap_cq_ext/intake/sap_gate.py.

Two-stage: regex over the 25-product alias map; if nothing (or weak-only {IAS,SAP}),
one bounded yes/no LLM escalation that FAILS OPEN (True) on error. Pure regex part
needs no AI Core.
"""
from __future__ import annotations

import asyncio
import logging
import re

from .aicore import call_orch
from .settings import settings

logger = logging.getLogger(__name__)

PRODUCTS: dict[str, list[str]] = {
    "BTP": ["btp", "business technology platform", "buildpack", r"mta\.yaml", "mtar", r"\bmta\b",
            "approuter", r"xs-app\.json", "service key", "service binding"],
    "CAP": ["sap cap", "cloud application programming", r"cds\b",
            r"cap\s+(?:service|services|cds|model|project|application|handler|node|java)",
            r"@sap/cds", r"srv\.(?:before|after|on|reject)", r"cds\.", "@sap/cds"],
    "ABAP": ["abap", "rap", "abap restful", "loop at", "group by", "raise exception", "clean core",
             r"\badt\b", r"cl_[a-z0-9_]+", r"if_[a-z0-9_]+", "implicit enhancement"],
    "LeanIX": ["leanix", "fact sheet", "factsheet"],
    "S/4HANA": [r"s/?4\s*hana", "s4hana"],
    "HANA": ["hana"],
    "Fiori": ["fiori", "fiori elements", "launchpad"],
    "UI5": ["ui5", "sapui5", "openui5"],
    "Datasphere": ["datasphere", "dwc"],
    "Integration Suite": ["integration suite", "cpi", "cloud integration"],
    "Build": ["sap build", "build work zone", "work zone", "workzone"],
    "Gateway": ["sap gateway", "odata gateway", "odata"],
    "IAS": [r"\bias\b", "identity authentication"],
    "XSUAA": ["xsuaa"],
    "SuccessFactors": ["successfactors", "sfsf"],
    "Ariba": ["ariba"],
    "Concur": ["concur"],
    "SAC": ["analytics cloud", r"sac\s+(?:story|stories|model|planning|tenant|dashboard)"],
    "Kyma": ["kyma"],
    "Cloud Foundry": ["cloud foundry", r"cf\s+(?:push|login|deploy|apps?|spaces?|target|marketplace)"],
    "Joule": ["joule"],
    "AI Core": ["ai core", "gen ?ai hub", "generative ai hub"],
    "Cloud SDK": ["cloud sdk"],
    "Hyperspace": ["hyperspace", "xmake", "piper"],
    "SAP": [r"\bsap\b"],
}

_COMPILED = {n: re.compile(r"\b(?:%s)\b" % "|".join(a), re.IGNORECASE) for n, a in PRODUCTS.items()}
WEAK_PRODUCTS: frozenset[str] = frozenset({"IAS", "SAP"})


def detect(text: str) -> set[str]:
    if not text:
        return set()
    return {n for n, rx in _COMPILED.items() if rx.search(text)}


def is_weak_only(products: set[str]) -> bool:
    return bool(products) and products <= WEAK_PRODUCTS


_SAP_YESNO_SYS = (
    "You are a strict binary classifier. Decide if the following text is about an "
    "SAP product, SAP technology, or the developer/workplace tooling SAP engineers "
    "use (e.g. BTP, CAP, HANA, Fiori, ABAP, Kyma, Joule, XSUAA, plus Jira/GitHub/"
    "Teams in an SAP context). Answer with ONLY one word: YES or NO."
)


async def _llm_is_sap(text: str) -> bool:
    s = settings()
    prompt = f"TEXT:\n{text[:4000]}\n\nIs this SAP-related? Answer YES or NO."
    try:
        raw = await asyncio.wait_for(
            asyncio.to_thread(call_orch, prompt, _SAP_YESNO_SYS, 0), timeout=s.judge_wallclock_timeout_s
        )
    except Exception as exc:  # noqa: BLE001
        logger.warning("SAP yes/no LLM failed (%s); failing open to SAP", exc)
        return True
    return "yes" in (raw or "").strip().lower()[:8]


async def gate(text: str, *, escalate: bool = True) -> dict:
    """Return {sap_relevant, reason, detected_products[], escalated}."""
    products = detect(text)
    strong = bool(products) and not is_weak_only(products)
    if strong:
        return {"sap_relevant": True, "reason": "", "detected_products": sorted(products), "escalated": False}
    # 0 products, or weak-only -> escalate (fails open)
    if escalate:
        ok = await _llm_is_sap(text)
        return {
            "sap_relevant": ok,
            "reason": "" if ok else "no SAP product detected",
            "detected_products": sorted(products),
            "escalated": True,
        }
    ok = bool(products)
    return {
        "sap_relevant": ok,
        "reason": "" if ok else "no SAP product detected",
        "detected_products": sorted(products),
        "escalated": False,
    }
