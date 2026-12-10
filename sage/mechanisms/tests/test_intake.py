"""Intake: offline logic (no AI Core) + decide fixtures for deterministic bands."""
import asyncio, json, os
from app import gate as G, decide as D, distill as DI
from fastapi.testclient import TestClient
from app.main import app
client = TestClient(app)
FIX = os.path.join(os.path.dirname(__file__),"..","..","..","contracts","fixtures","mechanisms")

# --- gate (pure regex part, no LLM) ---
def test_gate_detect_strong():
    # bare "CAP" is deliberately NOT matched (English word "cap"); needs CAP context
    assert "CAP" in G.detect("my CAP service uses cds") and "XSUAA" in G.detect("xsuaa")
    assert "CAP" not in G.detect("put a cap on the queue")  # precision fix
def test_gate_weak_only():
    assert G.is_weak_only({"SAP"}) and G.is_weak_only({"IAS","SAP"})
    assert not G.is_weak_only({"CAP"}) and not G.is_weak_only(set())
def test_gate_25_products():
    assert len(G.PRODUCTS) == 25
def test_gate_strong_no_escalation():
    # "Cloud Foundry" is a strong (non-weak) product -> relevant, no LLM escalation
    r = asyncio.run(G.gate("deploy an app to Cloud Foundry with cf push", escalate=False))
    assert r["sap_relevant"] and not r["escalated"] and "Cloud Foundry" in r["detected_products"]

# --- decide band (pure) ---
def test_band():
    assert D.classify_band(None)=="novel"
    assert D.classify_band(0.05)=="near_dup"
    assert D.classify_band(0.10)=="near_dup"
    assert D.classify_band(0.30)=="novel"
    assert D.classify_band(0.20)=="gray"
def test_parse_judge():
    assert D._parse_judge('FINAL: {"action":"duplicate","index":1}',3)=={"action":"duplicate","index":1}
    assert D._parse_judge('FINAL: {"action":"duplicate","index":9}',3)=={"action":"create","index":None}  # oob
    assert D._parse_judge('garbage',3)=={"action":"create","index":None}

# --- decide fixtures: the deterministic (non-gray) cases need no AI Core ---
def test_decide_fixtures_deterministic():
    for c in json.load(open(os.path.join(FIX,"intake_decide.json"))):
        if c["name"] in ("decide_gray_judge_duplicate","decide_gray_judge_create"):
            continue  # gray needs the LLM
        r = client.post("/v1/intake/decide", json=c["request"])
        assert r.status_code==200, (c["name"], r.text)
        got=r.json(); exp=c["response"]
        for k in ("action","band","duplicate_of","distance"):
            assert got[k]==exp[k], f"{c['name']}.{k}: {got[k]} != {exp[k]}"

# --- distill JSON extract + fallback (pure) ---
def test_distill_extract_and_fallback():
    i = DI._build_insight("Q?","A.", '```json\n{"summary":"S","detail":"D","action":"X"}\n```')
    assert i=={"summary":"S","detail":"D","action":"X"}
    i2 = DI._build_insight("the question","the answer","not json")
    assert i2["summary"]=="the question" and i2["action"]=="the answer"  # fallback
