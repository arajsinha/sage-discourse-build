#!/usr/bin/env python3
"""Capture today's LIVE SAGE baseline -> baseline.json (plan task C7).

The yardstick every acceptance gate compares against (plan §10). Runs the 128-Q
eval (100 in-scope matching/partial + 28+ out-of-scope) against the deployed SAGE
semantic search (embed -> pgvector -> gpt-5-mini judge) and scores:
  r@1 / r@5      — target KU in returned top-1 / top-5
  false_accept   — out-of-scope query that got a non-empty answer (abstention miss)
  false_reject   — in-scope query the judge abstained on
  latency p50/p95, wall time

Differences from the older bench_128.py (why this exists):
  - endpoint: GET /api/v1/sap/knowledge/search (the MCP search path), not the old
    /api/v1/knowledge domains-filter endpoint.
  - auth: reads are IAS-gated now; sends Authorization: Bearer <token> from
    mcp/ias_auth.py (interactive login done once; token cached).
Read-only: no writes to SAGE. Hits the live judge once per query (gpt-5-mini cost).

Usage: python capture_baseline.py [--workers 4] [--limit N] [--out baseline.json]
"""
import argparse
import concurrent.futures as cf
import hashlib
import json
import statistics as st
import sys
import time
from pathlib import Path

import httpx

BASE = "https://cq.c9ff5e0.kyma.ondemand.com"
SEARCH = "/api/v1/sap/knowledge/search"
DS = Path(__file__).resolve().parent / "dataset"


def _ias_token() -> str:
    """Get a cached IAS token. ias_auth lives in the SAGE repo's mcp/ (this script
    runs against LIVE SAGE for the baseline, read-only). Imported lazily so the file
    is importable in the fork even though SAGE/mcp isn't vendored here. Point
    SAGE_IAS_AUTH_DIR at the SAGE mcp/ dir, or run from a checkout that has it."""
    import os
    cand = [os.environ.get("SAGE_IAS_AUTH_DIR"),
            str(Path(__file__).resolve().parents[1] / "mcp"),
            str(Path.home() / "Developer" / "SAP Partner LoB NSA" / "SAGE" / "mcp")]
    for d in cand:
        if d and (Path(d) / "ias_auth.py").exists():
            sys.path.insert(0, d)
            import ias_auth
            return ias_auth.get_access_token(interactive=False)
    raise SystemExit("ias_auth.py not found; set SAGE_IAS_AUTH_DIR to SAGE/mcp (live baseline only).")



def target_so_qid(target: str | None) -> int | None:
    """Dataset targets are 'q_<soQuestionId>' (e.g. q_29851). The live SO-imported
    corpus exposes that as extensions['so:question_id'] (int). Match on that, NOT on
    md5(target) — the old bench's ku_<md5> bridge was for a different loader."""
    if not target:
        return None
    s = str(target)
    if s.startswith("q_"):
        s = s[2:]
    try:
        return int(s)
    except ValueError:
        return None


def _result_so_qid(item: dict) -> int | None:
    ext = item.get("extensions") or {}
    v = ext.get("so:question_id")
    try:
        return int(v) if v is not None else None
    except (TypeError, ValueError):
        return None


def load_queries():
    d = json.loads((DS / "eval_128.json").read_text())
    return d["questions"]


def call(tok, q, limit=5, timeout=90.0):
    t0 = time.time()
    try:
        # own client per call — httpx.Client is not safe to share across threads
        r = httpx.get(BASE + SEARCH, params={"query": q, "limit": limit},
                      headers={"Authorization": f"Bearer {tok}"}, timeout=timeout)
        dt = time.time() - t0
        if r.status_code != 200:
            return {"ok": False, "sec": dt, "code": r.status_code, "ids": []}
        d = r.json()
        items = d.get("data", d) if isinstance(d, dict) else d
        items = items or []
        return {"ok": True, "sec": dt, "code": 200,
                "ids": [it.get("id") for it in items],
                "qids": [_result_so_qid(it) for it in items]}
    except Exception as e:  # noqa: BLE001
        return {"ok": False, "sec": time.time() - t0, "code": -1, "err": str(e)[:120], "ids": [], "qids": []}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--workers", type=int, default=4)
    ap.add_argument("--limit", type=int, default=None, help="cap number of queries (debug)")
    ap.add_argument("--out", default=str(Path(__file__).resolve().parent / "baseline.json"))
    a = ap.parse_args()

    tok = _ias_token()
    queries = load_queries()
    if a.limit:
        queries = queries[: a.limit]

    # target so-question-id for in-scope (have a target); out-of-scope have target None
    for q in queries:
        q["target_qid"] = target_so_qid(q.get("target"))

    results = {}
    t_wall = time.time()
    with cf.ThreadPoolExecutor(max_workers=a.workers) as ex:
        futs = {ex.submit(call, tok, q["q"]): q["id"] for q in queries}
        for fut in cf.as_completed(futs):
            results[futs[fut]] = fut.result()
    wall = time.time() - t_wall

    # score
    by = {q["id"]: q for q in queries}
    r1 = r5 = n_inscope = 0
    false_accept = false_reject = n_oos = 0
    lat = []
    errors = 0
    for qid, res in results.items():
        q = by[qid]
        if not res["ok"]:
            errors += 1
            continue  # measurement failure — exclude from quality metrics entirely
        lat.append(res["sec"])
        qids = res.get("qids", [])
        inscope = q.get("target_qid") is not None
        if inscope:
            n_inscope += 1
            if not qids:
                false_reject += 1  # abstained on an in-scope query
            else:
                tgt = q["target_qid"]
                if qids[:1] == [tgt]:
                    r1 += 1
                if tgt in qids[:5]:
                    r5 += 1
        else:
            n_oos += 1
            if res.get("ids"):  # returned something for an out-of-scope query
                false_accept += 1

    def pct(a, b):
        return round(a / b, 4) if b else None

    # surface errors explicitly — a baseline with errors is not a baseline
    err_detail = [{"id": qid, "code": r.get("code"), "err": r.get("err")}
                  for qid, r in results.items() if not r["ok"]]

    baseline = {
        "captured_at": time.strftime("%Y-%m-%dT%H:%M:%S%z"),
        "target": "sage-live",
        "endpoint": BASE + SEARCH,
        "model": "gpt-5-mini",
        "dataset": "eval_128.json",
        "workers": a.workers,
        "n_queries": len(queries),
        "n_inscope": n_inscope,
        "n_out_of_scope": n_oos,
        "errors": errors,
        "error_detail": err_detail,
        "metrics": {
            "recall_at_1": pct(r1, n_inscope),
            "recall_at_5": pct(r5, n_inscope),
            "false_accept": false_accept,
            "false_accept_rate": pct(false_accept, n_oos),
            "false_reject": false_reject,
            "false_reject_rate": pct(false_reject, n_inscope),
        },
        "latency_s": {
            "mean": round(st.mean(lat), 2) if lat else None,
            "p50": round(st.median(lat), 2) if lat else None,
            "p95": round(sorted(lat)[int(len(lat) * 0.95)], 2) if len(lat) > 1 else None,
            "max": round(max(lat), 2) if lat else None,
        },
        "wall_s": round(wall, 1),
    }
    Path(a.out).write_text(json.dumps(baseline, indent=2) + "\n")
    print(json.dumps(baseline, indent=2))
    print(f"\nwrote {a.out}")


if __name__ == "__main__":
    main()
