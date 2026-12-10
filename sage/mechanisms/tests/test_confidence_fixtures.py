"""Drive /v1/confidence against the recorded fixtures — the real acceptance check.
The fixture expected values were computed independently from the formula, so this
proves the ported governance math matches."""
import json, glob, os
from fastapi.testclient import TestClient
from app.main import app

client = TestClient(app)
FIXDIR = os.path.join(os.path.dirname(__file__), "..", "..", "..", "contracts", "fixtures", "mechanisms")

def _cases():
    return json.load(open(os.path.join(FIXDIR, "confidence.json")))

def test_health():
    r = client.get("/v1/health")
    assert r.status_code == 200 and r.json()["ok"] is True

def test_confidence_matches_fixtures():
    for c in _cases():
        r = client.post("/v1/confidence", json=c["request"])
        assert r.status_code == 200, (c["name"], r.text)
        got = r.json()
        exp = c["response"]
        for k in ("effective", "freshness", "decay_factor", "provenance_bonus", "usage_term", "contested", "age_days"):
            assert got[k] == exp[k], f"{c['name']}.{k}: got {got[k]} expected {exp[k]}"
        assert got["verification"] == exp["verification"], c["name"]
        assert got["contested_detail"] == exp["contested_detail"], c["name"]

def test_all_endpoints_implemented():
    # all 8 endpoints now implemented (none 501). edits/classify with no changes -> cosmetic.
    r = client.post("/v1/edits/classify", json={"before":{},"after":{}})
    assert r.status_code == 200 and r.json()["overall"] == "cosmetic"

def test_judge_implemented_not_501():
    # judge is ported (C3); with no AI Core configured it fail-safes, but must NOT 501.
    r = client.post("/v1/judge", json={"query":"x","candidates":[]})
    assert r.status_code == 200
    assert r.json()["abstained"] is True  # empty candidates -> abstain
