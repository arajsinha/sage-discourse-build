# Mechanisms service — integration guide (for the discourse-sage plugin, B)

How the Discourse plugin (Ruby) calls the SAGE mechanisms service (contract C1). The
service is **stateless**: it computes, the plugin stores. Every input goes in the request
body; nothing is read from a DB by the service. Written by C (who built the service +
hit all the traps below).

Base URL: `SAGE_MECHANISMS_URL` (C5 runtime, default `http://sage-mechanisms:8090`).
All paths under `/v1`. JSON in, JSON out. See `contracts/mechanisms.openapi.yaml` for the
full schema; this doc is the practical "how to call it + what bites you" layer.

---

## The 8 endpoints, and who calls them when

| Endpoint | Plugin calls it when | Returns |
|---|---|---|
| `GET /v1/health` | readiness probe | `{ok, contract_version, embed_model, judge_model, judge_deployment}` |
| `POST /v1/embed` | loading a KU, or embedding a search query | a 384-float vector (or `{vectors:[...]}` for a batch) |
| `POST /v1/judge` | agent search: after the HNSW query returns candidates | `{abstained, fail_safe, kept:[{id,rank}]}` |
| `POST /v1/intake/gate` | propose: first, is this SAP? | `{sap_relevant, reason, detected_products[], escalated}` |
| `POST /v1/intake/distill` | propose: turn Q&A into a KU insight | `{insight:{summary,detail,action}, detected_products[]}` |
| `POST /v1/intake/decide` | propose: create / merge / reject | `{action, band, duplicate_of, distance, judge_used, react_steps, reason}` |
| `POST /v1/confidence` | rendering a KU / ranking | `{effective, freshness, contested, verification, ...}` |
| `POST /v1/edits/classify` | post edited hook | `{overall, per_field}` |

**The plugin owns all state.** The service never sees the DB. So:
- For `/judge` and `/decide`, the plugin runs the HNSW query itself and passes the
  candidates/neighbours (with their cosine `distance`) in the request body.
- For `/confidence`, the plugin passes the KU's stored confidence, evidence list, flags,
  confirmations, and (optional) usage counts — the service does the math and hands back
  the number to store/show.
- Evidence-append, flag/confirm recording, supersede-linking: **plugin writes, not
  service endpoints.** The service only computes the resulting number via `/confidence`.

---

## The write path (propose), step by step

The plugin's `propose` drives this sequence (the service does NOT orchestrate it):

```
1. POST /v1/intake/gate   { text: question + "\n\n" + answer }
     -> if sap_relevant == false: stop, return reason. (gate FAILS OPEN — see traps.)
2. POST /v1/intake/distill { question, answer, tags }
     -> insight{summary,detail,action} + detected_products[]
     -> plugin builds domains = tags + detected_products.map(&:downcase)  (fallback ["sap"])
3. POST /v1/embed          { kind:"ku", ku: insight }
     -> 384-float vector. Plugin runs HNSW over sage_ku_embeddings to get top-k neighbours.
4. POST /v1/intake/decide  { draft: insight, neighbours:[{id,summary,detail,action,domains,distance}], supersedes? }
     -> action: create | duplicate | rejected_non_sap
5. plugin acts:
     create    -> insert KU row + post the reply as the user's agent bot + queue reviewable
     duplicate -> bump the existing KU's confirmations (duplicate_of)
     rejected  -> return reason
```

## The read path (agent search)

```
1. POST /v1/embed  { kind:"query", text: query }   -> query vector
2. plugin: HNSW top-20 over sage_ku_embeddings, INSIDE the Guardian visible scope
3. POST /v1/judge  { query, candidates:[{id,summary,detail,action,domains,distance}] (<=20) }
     -> kept:[{id,rank}]  (or abstained:true -> return honest "no answer")
4. plugin: for each kept KU, POST /v1/confidence to get effective/freshness/contested
5. group by question, order, return
```

---

## Request shapes that bite (copy these exactly)

**Candidate / neighbour** (for `/judge` and `/decide`) — the plugin builds these from its
own KU rows + the HNSW distances:
```json
{ "id": "ku_<32 hex>", "summary": "...", "detail": "...", "action": "...",
  "domains": ["cap","xsuaa"], "distance": 0.14 }
```
`distance` is **cosine distance** (pgvector `<=>`, lower = closer). NOT similarity.

**/v1/confidence** — pass the KU's stored state; `usage` is optional:
```json
{ "stored": 0.6, "confirmations": 2,
  "first_observed": "2026-06-01T00:00:00Z", "last_confirmed": "2026-11-01T00:00:00Z",
  "evidence": [{"tier":"tested","by":"i123456","env":"BTP CF","at":"2026-11-01T00:00:00Z"}],
  "flags": [{"reason":"stale"}],
  "usage": {"accepted":4,"applications":2,"rejected":1},
  "now": "2026-12-01T00:00:00Z" }
```

**/v1/edits/classify** — before/after field dicts (only changed fields need sending):
```json
{ "before": {"action":"old steps","domains":["cap"]},
  "after":  {"action":"new steps","domains":["cap","kyma"]} }
```

---

## TRAPS (things that cost C real debugging — don't rediscover them)

1. **`/judge` and `/decide` neighbours carry COSINE DISTANCE, lower = closer.** Every
   threshold (dedup `dup_max 0.10` / `novel_min 0.30`) is in distance. If the plugin sends
   similarity, every decision inverts.

2. **The embed recipe MUST match byte-for-byte** (`contracts/embed-recipe.md`). The service
   owns it; the plugin should embed via `/v1/embed` rather than re-implementing bge-small in
   Ruby — one recipe, one place. If the plugin ever embeds itself, it must use the exact
   recipe (`"\n\n".join([summary,detail,action])`, strip, cap 2048, no stored prefix; query
   prefix `"Represent this sentence for searching relevant passages: "`) or dedup distances
   become meaningless. Verified: the recipe reproduces the corpus to cosine 1.000000.

3. **`/intake/gate` FAILS OPEN.** On any LLM error it returns `sap_relevant: true`. That's
   intentional (don't silently drop real submissions), but it means the Discourse review
   queue is the real backstop for off-topic junk — keep that queue.

4. **`/judge` has three outcomes, not two:** `abstained:true` (judge said none fit — return
   honest "no answer"), `fail_safe:true` (an error forced the first-5 fallback — degraded,
   not a real judgment; log it), and the normal kept list. The plugin's HTTP timeout to
   `/judge` must exceed the judge's 25s wall-clock cap (set it ~30s+).

5. **The live `/sap/knowledge/search` on SAGE returns raw pgvector candidates WITHOUT the
   judge** when the judge is off — so "got results" ≠ "judged". In Discourse, the plugin
   runs HNSW then explicitly calls `/v1/judge`; don't assume a search endpoint abstains for you.

6. **AI Core deployment id trap (A / ops):** `AICORE_ORCH_DEPLOYMENT` in the source `.env`
   has an inline `# comment` on the same line. Strip inline comments when loading creds into
   the Kyma Secret, or the service 404s "Deployment not found". (The service's settings.py
   strips them; the Secret must not carry the comment.)

7. **Model: gpt-5-mini, and use max_tokens=0 for short-answer LLM calls.** gpt-5-mini returns
   an EMPTY string under a tiny max_tokens (reasoning eats the budget). The service already
   handles this; noted so nobody "optimizes" it back.

---

## Testing against the service with no live AI Core

Use the Prism mock of the contract (no AI Core, deterministic):
```
npx @stoplight/prism-cli mock contracts/mechanisms.mock.yaml --port 8090
# pick a recorded case:
curl -s localhost:8090/v1/confidence -X POST -H 'content-type: application/json' \
  -H 'Prefer: example=confidence_fresh_single_evidence' -d @req.json
```
See `contracts/fixtures/MOCK-RUNBOOK.md`. The plugin's rspec/JS suite should run against
this mock until integration (plan §10), then swap `SAGE_MECHANISMS_URL` to the real service.
