"""/v1/embed wiring — embedder HTTP call mocked (no model download, no contention).
Verifies recipe-correct text + single/batch shapes + 503 on embedder-down."""
import httpx, pytest
from fastapi.testclient import TestClient
from app.main import app
from app import embedder_client as EC
from app.embed import BGE_QUERY_PREFIX
client = TestClient(app)

def test_text_for_recipe(monkeypatch):
    assert EC._text_for({"kind":"query","text":"hello"}) == BGE_QUERY_PREFIX+"hello"
    assert EC._text_for({"kind":"ku","ku":{"summary":"S","detail":"D","action":"A"}}) == "S\n\nD\n\nA"

def test_embed_single(monkeypatch):
    monkeypatch.setattr(EC, "_predict", lambda texts: [[0.1]*384 for _ in texts])
    r = client.post("/v1/embed", json={"kind":"query","text":"x"})
    assert r.status_code==200 and len(r.json())==384

def test_embed_batch(monkeypatch):
    monkeypatch.setattr(EC, "_predict", lambda texts: [[0.0]*384 for _ in texts])
    r = client.post("/v1/embed", json={"items":[{"kind":"query","text":"a"},{"kind":"ku","ku":{"summary":"s","detail":"d","action":"act"}}]})
    assert r.status_code==200
    v=r.json()["vectors"]; assert len(v)==2 and all(len(x)==384 for x in v)

def test_embed_503_when_embedder_down(monkeypatch):
    def boom(texts): raise httpx.ConnectError("no embedder")
    monkeypatch.setattr(EC, "_predict", boom)
    r = client.post("/v1/embed", json={"kind":"query","text":"x"})
    assert r.status_code==503
