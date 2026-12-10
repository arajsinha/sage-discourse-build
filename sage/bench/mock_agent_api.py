"""Mock of the C3 agent API (the 5 MCP tools) for the acceptance suite.

Shapes copied from SAGE/mcp/mcp_server.py (the real @server.tool() signatures):
  search_knowledge(query, limit=5, domains=None, full=True) -> {count, query, results}
  propose_knowledge(question, answer, tags=None, ...) -> {decision, unit_id?, ...}
  confirm_knowledge(unit_id) -> {...}
  flag_knowledge(unit_id, reason) -> {...}
  get_stats() -> {...}

This is a MOCK so C's acceptance suite runs with no live Discourse / no AI Core
(plan §8: "the benchmark harness runs against the C3 mock until integration").
At integration, swap this for the real Discourse agent API — the suite is unchanged.

It carries just enough STATE to exercise the real behaviours the gates check:
a proposed KU becomes searchable; confirm/flag mutate it; a HIDDEN KU must drop out
of the very next search (the moderation-reaches-agents gate).
"""
from __future__ import annotations

import hashlib

VALID_FLAG = {"stale", "incorrect", "duplicate"}
VALID_TIER = {"tested", "applied", "reasoned"}


class MockAgentAPI:
    def __init__(self, seed: list[dict] | None = None):
        # unit = {id, summary, detail, action, domains, confirmations, flags, hidden}
        self._units: dict[str, dict] = {}
        for u in seed or []:
            self._units[u["id"]] = {**u, "confirmations": u.get("confirmations", 1),
                                    "flags": [], "hidden": False}

    def _mk_id(self, text: str) -> str:
        return "ku_" + hashlib.md5(text.encode()).hexdigest()

    def search_knowledge(self, query: str, limit: int = 5, domains=None, full: bool = True) -> dict:
        q = query.lower()
        hits = []
        for u in self._units.values():
            if u["hidden"]:
                continue  # hidden KUs never reach agents
            hay = f"{u['summary']} {u['detail']} {u['action']}".lower()
            if any(w in hay for w in q.split() if len(w) > 2):
                hits.append(u)
        hits = hits[:limit]
        results = [{"id": u["id"], "summary": u["summary"],
                    "confirmations": u["confirmations"], "flags": len(u["flags"])}
                   for u in hits]
        return {"count": len(results), "query": query, "results": results}

    def propose_knowledge(self, question: str, answer: str, tags=None,
                          evidence: str | None = None, tier: str | None = None, **_) -> dict:
        if evidence and tier not in VALID_TIER:
            return {"error": f"evidence requires tier in {sorted(VALID_TIER)}"}
        uid = self._mk_id(question + answer)
        if uid in self._units:
            return {"decision": "duplicate", "unit_id": uid}
        self._units[uid] = {"id": uid, "summary": question[:80], "detail": question,
                            "action": answer, "domains": tags or ["sap"],
                            "confirmations": 1, "flags": [], "hidden": False}
        return {"decision": "created", "unit_id": uid}

    def confirm_knowledge(self, unit_id: str) -> dict:
        u = self._units.get(unit_id)
        if not u:
            return {"error": "unit not found"}
        u["confirmations"] += 1
        return {"unit_id": unit_id, "confirmations": u["confirmations"]}

    def flag_knowledge(self, unit_id: str, reason: str) -> dict:
        if reason not in VALID_FLAG:
            return {"error": f"reason must be one of {sorted(VALID_FLAG)}"}
        u = self._units.get(unit_id)
        if not u:
            return {"error": "unit not found"}
        u["flags"].append(reason)
        return {"unit_id": unit_id, "flags": len(u["flags"])}

    def get_stats(self) -> dict:
        live = [u for u in self._units.values() if not u["hidden"]]
        return {"total": len(live), "hidden": sum(1 for u in self._units.values() if u["hidden"])}

    # --- not an agent tool; simulates a moderator/Discourse action for the test ---
    def _moderate_hide(self, unit_id: str) -> None:
        if unit_id in self._units:
            self._units[unit_id]["hidden"] = True
