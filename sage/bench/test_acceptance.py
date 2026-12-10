"""C7 acceptance suite — the 5 end-to-end flows from IMPLEMENTATION.md §8:
search, propose, confirm, flag, and hide-then-search.

Runs against the C3 agent-API MOCK (mock_agent_api.py) so it needs no live Discourse
and no AI Core. At integration, point `api` at the real Discourse agent API (same tool
names/shapes) and this suite runs unchanged — it IS the acceptance gate.

Each test maps to an acceptance gate:
  search            -> an agent gets answers (or honest none)
  propose           -> a new answer is created / deduped
  confirm / flag    -> trust signals mutate the KU, counted once
  hide-then-search  -> a moderator-hidden KU is gone from the VERY NEXT search
                       (plan gate: "0 hidden/deleted/private-category KUs returned")
"""
from __future__ import annotations

import pytest

from mock_agent_api import MockAgentAPI

SEED = [
    {"id": "ku_" + "a" * 32, "summary": "Bind XSUAA to a CAP app",
     "detail": "A CAP service needs an xsuaa binding and @sap/xssec",
     "action": "Add xsuaa to mta.yaml requires and bind", "domains": ["cap", "xsuaa"]},
    {"id": "ku_" + "b" * 32, "summary": "Deploy CAP to Cloud Foundry",
     "detail": "Build the mta and cf deploy", "action": "mbt build then cf deploy",
     "domains": ["cap", "cloud foundry"]},
]


@pytest.fixture
def api():
    return MockAgentAPI(seed=SEED)


def test_search_returns_relevant(api):
    r = api.search_knowledge("how to bind xsuaa")
    assert r["count"] >= 1
    assert any("xsuaa" in h["summary"].lower() for h in r["results"])


def test_search_honest_none_on_offtopic(api):
    r = api.search_knowledge("zzz nonexistent topic qqq")
    assert r["count"] == 0  # honest 'no answer', not a forced pick


def test_propose_creates_then_searchable(api):
    before = api.get_stats()["total"]
    p = api.propose_knowledge("How to rotate an XSUAA secret with zero downtime?",
                              "Add a second binding, roll traffic, remove the old one.",
                              tags=["xsuaa"])
    assert p["decision"] == "created" and p["unit_id"]
    assert api.get_stats()["total"] == before + 1
    # the new KU is now findable
    r = api.search_knowledge("rotate xsuaa secret downtime")
    assert any(h["id"] == p["unit_id"] for h in r["results"])


def test_propose_dedupes(api):
    a = api.propose_knowledge("dup question here", "dup answer here")
    b = api.propose_knowledge("dup question here", "dup answer here")
    assert a["decision"] == "created" and b["decision"] == "duplicate"
    assert a["unit_id"] == b["unit_id"]


def test_confirm_increments(api):
    uid = SEED[0]["id"]
    r1 = api.confirm_knowledge(uid)
    assert r1["confirmations"] == 2  # seed starts at 1
    r2 = api.confirm_knowledge(uid)
    assert r2["confirmations"] == 3


def test_flag_valid_and_invalid(api):
    uid = SEED[0]["id"]
    assert api.flag_knowledge(uid, "stale")["flags"] == 1
    assert "error" in api.flag_knowledge(uid, "bogus-reason")  # invalid reason rejected
    assert api.flag_knowledge(uid, "incorrect")["flags"] == 2


def test_hide_then_search_drops_it(api):
    """The moderation gate: a hidden KU must be gone from the VERY NEXT search."""
    uid = SEED[0]["id"]
    # present before
    assert any(h["id"] == uid for h in api.search_knowledge("bind xsuaa cap")["results"])
    # moderator hides it
    api._moderate_hide(uid)
    # gone on the next search — no stale window
    assert all(h["id"] != uid for h in api.search_knowledge("bind xsuaa cap")["results"])
    # and not counted in live stats
    assert api.get_stats()["hidden"] == 1


def test_evidence_requires_valid_tier(api):
    bad = api.propose_knowledge("q", "a", evidence="I tested it", tier="guessed")
    assert "error" in bad
    ok = api.propose_knowledge("q2", "a2", evidence="I tested it", tier="tested")
    assert ok["decision"] == "created"
