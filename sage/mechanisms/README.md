# sage/mechanisms — the stateless mechanisms service (workstream C)

FastAPI service implementing contract C1 (`contracts/mechanisms.openapi.yaml`). Stateless:
no database, no vectors. Discourse (B) owns data + embedding + HNSW search; this service
computes (LLM + math). Every input arrives in the request body.

## Status (C1 skeleton + C5 core)
| endpoint | status | task |
|---|---|---|
| `/v1/health` | ✅ implemented | C1 |
| `/v1/confidence` | ✅ implemented, tested against fixtures | C5 (core) |
| `/v1/judge` | 501 | C3 (needs AI Core) |
| `/v1/intake/gate` | 501 | C4 (needs AI Core) |
| `/v1/intake/distill` | 501 | C4 (needs AI Core) |
| `/v1/intake/decide` | 501 | C4 (needs AI Core) |
| `/v1/edits/classify` | 501 | C6 (new code) |

The 501s are deliberate — **no fake LLM responses**. Until the real ports land and AI Core
creds are wired, use the Prism mock (`contracts/mechanisms.mock.yaml`) for those endpoints.

## Run
```
pip install -e '.[dev]'
uvicorn app.main:app --port 8090
curl localhost:8090/v1/health
```

## Test
```
pytest -q        # tests/test_confidence_fixtures.py drives /v1/confidence against the
                 # recorded fixtures; values were computed independently from the formula.
```

## Layout
- `app/models.py` — Pydantic models mirroring the contract (distance not similarity; 3-field insight).
- `app/confidence.py` — ported governance.py math (decay + provenance + usage), pure.
- `app/main.py` — the FastAPI app.
- `tests/` — fixture-driven acceptance tests.

## Not done yet (gated)
- C3/C4 ports need the contract frozen + AI Core creds (`AICORE_*`, `JUDGE_*`, `INTAKE_*` env).
- C6 edit classifier is new code (contract shape is v0/unstable).
- C7 benchmarks / C9 load live elsewhere in `sage/bench/`.
