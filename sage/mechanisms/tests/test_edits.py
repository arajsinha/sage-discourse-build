"""Edit classifier (C6): tag rules exhaustive (deterministic), text path mocked, fixtures."""
import json, os, asyncio
from fastapi.testclient import TestClient
from app.main import app
from app import edits as E
client = TestClient(app)
FIX = os.path.join(os.path.dirname(__file__),"..","..","..","contracts","fixtures","mechanisms")

# --- tag rules: deterministic, no LLM ---
def test_domain_added_substantive():
    assert E.classify_tags({"domains":["cap"]},{"domains":["cap","kyma"]})["domains"]=="substantive"
def test_domain_removed_scope_narrow():
    assert E.classify_tags({"domains":["cap","kyma"]},{"domains":["cap"]})["domains"]=="scope-narrow"
def test_domain_add_and_remove_counts_as_add():
    # add takes precedence (widening dominates)
    assert E.classify_tags({"domains":["cap"]},{"domains":["kyma"]})["domains"]=="substantive"
def test_pattern_change_metadata():
    assert E.classify_tags({"pattern":"how-to"},{"pattern":"troubleshooting"})["pattern"]=="metadata"
def test_lang_framework_metadata():
    t=E.classify_tags({"languages":["js"]},{"languages":["js","java"]})
    assert t["languages"]=="metadata"
def test_no_tag_change_omitted():
    assert E.classify_tags({"domains":["cap"],"pattern":"x"},{"domains":["cap"],"pattern":"x"})=={}

# --- overall roll-up ---
def test_overall_scope_narrow_not_substantive():
    # pure domain removal -> scope-narrow -> overall cosmetic (not a substantive content change)
    r=asyncio.run(E.classify({"domains":["cap","kyma"]},{"domains":["cap"]}))
    assert r["per_field"]["domains"]=="scope-narrow" and r["overall"]=="cosmetic"
def test_overall_metadata_only_cosmetic():
    r=asyncio.run(E.classify({"pattern":"a"},{"pattern":"b"}))
    assert r["overall"]=="cosmetic"

# --- text path mocked (no AI Core) ---
def test_text_substantive_rolls_up(monkeypatch):
    async def fake(field,b,a): return "substantive"
    monkeypatch.setattr(E,"_classify_text_field",fake)
    r=asyncio.run(E.classify({"action":"delete the binding"},{"action":"add a 2nd binding, roll, remove old"}))
    assert r["per_field"]["action"]=="substantive" and r["overall"]=="substantive"
def test_unchanged_text_no_call(monkeypatch):
    called={"n":0}
    async def fake(field,b,a): called["n"]+=1; return "substantive"
    monkeypatch.setattr(E,"_classify_text_field",fake)
    r=asyncio.run(E.classify({"summary":"same","detail":"d"},{"summary":"same","detail":"d"}))
    assert called["n"]==0 and r["overall"]=="cosmetic"  # nothing changed

# --- fixtures (tag-rule ones are deterministic; the substantive-action one needs LLM -> skip live) ---
def test_fixture_tag_rules():
    for c in json.load(open(os.path.join(FIX,"edits_classify.json"))):
        if c["name"]!="edit_tag_rules": continue
        r=client.post("/v1/edits/classify", json=c["request"])
        assert r.status_code==200
        got=r.json(); exp=c["response"]
        assert got["per_field"].get("domains")==exp["per_field"].get("domains")
        assert got["per_field"].get("pattern")==exp["per_field"].get("pattern")
