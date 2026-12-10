#!/usr/bin/env python3
"""Build a Prism-servable mock spec from the contract + recorded fixtures.

Reads contracts/mechanisms.openapi.yaml and the fixtures in
contracts/fixtures/mechanisms/*.json, and writes contracts/mechanisms.mock.yaml
with each fixture injected as a named `examples` entry on its endpoint's request
body and 200 response. Prism serves these as deterministic responses:

    prism mock contracts/mechanisms.mock.yaml --port 8090
    # then pick a case with the Prefer header:
    curl -s localhost:8090/v1/confidence -X POST -H 'content-type: application/json' \
         -H 'Prefer: example=confidence_fresh_single_evidence' -d @some.json

The hand-authored contract stays the single source of truth; this file is generated.
Run: python3 notes/build_mock_spec.py   (from sage-discourse-prep/)
"""
import json, glob, copy, yaml

SPEC = "contracts/mechanisms.openapi.yaml"
OUT = "contracts/mechanisms.mock.yaml"
FIXTURES = "contracts/fixtures/mechanisms/*.json"
# fixture file stem -> operationId
OP = {
    "judge": "judge", "intake_gate": "intakeGate", "intake_distill": "intakeDistill",
    "intake_decide": "intakeDecide", "confidence": "confidence",
    "edits_classify": "editsClassify", "health": "health",
}

def main():
    spec = yaml.safe_load(open(SPEC))
    # index operations by operationId
    op_by_id = {}
    for _p, ops in spec["paths"].items():
        for _m, op in ops.items():
            op_by_id[op["operationId"]] = op

    injected = 0
    for f in sorted(glob.glob(FIXTURES)):
        stem = f.split("/")[-1][:-5]
        if stem == "README":
            continue
        op = op_by_id[OP[stem]]
        for case in json.load(open(f)):
            name = case["name"]
            # response example on 200
            resp = op["responses"]["200"]["content"]["application/json"]
            resp.setdefault("examples", {})[name] = {
                "summary": case.get("description", name),
                "value": case["response"],
            }
            # request example (skip health / empty)
            if case.get("request"):
                rb = op.get("requestBody", {}).get("content", {}).get("application/json")
                if rb is not None:
                    rb.setdefault("examples", {})[name] = {
                        "summary": case.get("description", name),
                        "value": case["request"],
                    }
            injected += 1

    with open(OUT, "w") as fh:
        yaml.safe_dump(spec, fh, sort_keys=False, width=100, allow_unicode=True)
    print(f"wrote {OUT} with {injected} fixture examples injected")

if __name__ == "__main__":
    main()
