# C8 — Mechanisms mock runbook (for workstream B)

Run the C1 mechanisms contract as a local mock, no live AI Core. Lets B build and test
`plugins/discourse-sage` against deterministic responses.

## One-time
```
npm i -g @stoplight/prism-cli    # or use npx (below), no install
```

## Start the mock (deterministic, fixture-backed)
```
# from the fork root
npx @stoplight/prism-cli mock contracts/mechanisms.mock.yaml --port 8090
```
Endpoints are served under **/v1** (matching the service): `/v1/health`, `/v1/judge`,
`/v1/intake/gate`, `/v1/intake/distill`, `/v1/intake/decide`, `/v1/edits/classify`,
`/v1/confidence`.

## Pick a specific recorded case
Each fixture is a named example. Select it with the `Prefer` header:
```
curl -s localhost:8090/v1/confidence -X POST -H 'content-type: application/json' \
  -H 'Prefer: example=confidence_stale_contested_negative_usage' \
  -d '{"stored":0.55,"now":"2026-11-30T00:00:00+00:00"}'
# -> {"effective":0.3415,"freshness":"stale","contested":true,...}
```
Example names are the `name` field in `contracts/fixtures/mechanisms/*.json`. Without a
`Prefer` header, Prism returns the first example (or schema-generated data).

## Two spec files — which is which
- `contracts/mechanisms.openapi.yaml` — the **hand-authored contract** (single source of truth).
- `contracts/mechanisms.mock.yaml` — **generated**; the contract with the 22 fixtures injected
  as `examples` so Prism serves them. Regenerate after editing fixtures or the contract:
  ```
  python3 contracts/fixtures/build_mock_spec.py
  ```
  Never hand-edit the `.mock.yaml`.

## CI check (C8 "Done when: B's suite runs against them")
```
python3 contracts/fixtures/validate_fixtures.py   # 22 fixtures · 0 errors, exits non-zero on drift
```

## What the mock is and isn't
- The LLM endpoints (`/judge`, `/intake/gate`, `/intake/distill`, gray-band `/intake/decide`)
  record ONE plausible outcome each — contract-shape examples, NOT a claim the live model
  returns exactly this. Assert on shape + deterministic fields (bands, abstain flag, fail_safe).
- `/confidence` and `/edits/classify` tag-rules ARE deterministic — assert exact values.
- Swap the mock for the real service at integration (SAGE_MECHANISMS_URL), per the plan §10.
