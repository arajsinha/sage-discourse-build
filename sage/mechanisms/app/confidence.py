"""Confidence math — ported from SAGE mcp/governance.py (+ usage_term from
sap_cq_ext/retrieval/confidence.py). PURE: inputs arrive in the request, no DB.

Every constant copied from source (contracts/C1-constants-from-source.md). Verified
against contracts/fixtures/mechanisms/confidence.json (values match to 4dp).
"""
from __future__ import annotations

import math
from datetime import UTC, datetime

# decay
HALFLIFE_DAYS = 180.0
DECAY_FLOOR = 0.60
GRACE_DAYS = 30.0
# freshness
FRESH_MAX_DAYS = 90.0
STALE_MIN_DAYS = 365.0
# provenance
PROV_BONUS_MAX = 0.10
PROV_SUBMITTER_K = 3.0
PROV_ENV_WEIGHT = 0.30
# usage
USAGE_MAX = 0.10
USAGE_SCALE = 5.0


def _parse_ts(value: str | None) -> datetime | None:
    if not value:
        return None
    try:
        dt = datetime.fromisoformat(str(value))
        return dt if dt.tzinfo else dt.replace(tzinfo=UTC)
    except (TypeError, ValueError):
        return None


def _newest_ts(evidence: list[dict], first_observed, last_confirmed) -> datetime | None:
    cands = [_parse_ts(e.get("at")) for e in (evidence or [])]
    cands += [_parse_ts(last_confirmed), _parse_ts(first_observed)]
    cands = [c for c in cands if c]
    return max(cands) if cands else None


def _age_days(ts: datetime | None, now: datetime) -> float | None:
    return None if ts is None else max(0.0, (now - ts).total_seconds() / 86400.0)


def decay_factor(age: float | None) -> float:
    if age is None:
        return DECAY_FLOOR
    if age <= GRACE_DAYS:
        return 1.0
    raw = 0.5 ** ((age - GRACE_DAYS) / HALFLIFE_DAYS)
    return DECAY_FLOOR + (1.0 - DECAY_FLOOR) * raw


def provenance_bonus(evidence: list[dict]) -> float:
    ev = evidence or []
    s = len({e.get("by") for e in ev if e.get("by")})
    e = len({x.get("env") for x in ev if x.get("env")})
    sub = s / (s + PROV_SUBMITTER_K) if s else 0.0
    env = e / (e + PROV_SUBMITTER_K) if e else 0.0
    return PROV_BONUS_MAX * ((1.0 - PROV_ENV_WEIGHT) * sub + PROV_ENV_WEIGHT * env)


def usage_term(usage: dict | None) -> float:
    if not usage:
        return 0.0
    pos = (usage.get("accepted", 0) or 0) + (usage.get("applications", 0) or 0)
    neg = usage.get("rejected", 0) or 0
    net = pos - neg
    return 0.0 if net == 0 else USAGE_MAX * math.tanh(net / USAGE_SCALE)


def freshness(age: float | None) -> str:
    if age is None:
        return "stale"
    if age <= FRESH_MAX_DAYS:
        return "fresh"
    if age >= STALE_MIN_DAYS:
        return "stale"
    return "aging"


def _clamp01(v: float) -> float:
    return max(0.0, min(1.0, v))


def compute(req: dict) -> dict:
    """req matches ConfidenceRequest. Returns a dict matching ConfidenceResponse."""
    now = _parse_ts(req["now"]) or datetime.now(UTC)
    evidence = req.get("evidence", []) or []
    flags = req.get("flags", []) or []
    usage = req.get("usage")

    age = _age_days(_newest_ts(evidence, req.get("first_observed"), req.get("last_confirmed")), now)
    dfac = decay_factor(age)
    prov = provenance_bonus(evidence)
    uterm = usage_term(usage)
    stored = float(req["stored"])
    effective = _clamp01(stored * dfac + prov + uterm)

    submitters = {e.get("by") for e in evidence if e.get("by")}
    envs = {e.get("env") for e in evidence if e.get("env")}
    tier_counts: dict[str, int] = {}
    for e in evidence:
        t = e.get("tier")
        if t:
            tier_counts[t] = tier_counts.get(t, 0) + 1
    flag_reasons: dict[str, int] = {}
    for f in flags:
        r = f.get("reason")
        if r:
            flag_reasons[r] = flag_reasons.get(r, 0) + 1

    has_support = bool(evidence) or (req.get("confirmations", 0) or 0) > 1
    contested = has_support and bool(flags)

    return {
        "effective": round(effective, 4),
        "freshness": freshness(age),
        "age_days": None if age is None else round(age, 1),
        "decay_factor": round(dfac, 4),
        "provenance_bonus": round(prov, 4),
        "usage_term": round(uterm, 4),
        "contested": contested,
        "verification": {
            "distinct_submitters": len(submitters),
            "distinct_envs": len(envs),
            "tier_counts": tier_counts,
            "total": len(evidence),
        },
        "contested_detail": {
            "evidence_count": len(evidence),
            "flag_count": len(flags),
            "flag_reasons": flag_reasons,
        },
    }
