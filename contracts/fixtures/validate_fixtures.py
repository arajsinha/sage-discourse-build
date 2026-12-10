#!/usr/bin/env python3
"""Validate every recorded fixture against the C1 contract schemas.
C8 'Done when': B's suite runs against these with no live AI Core.
Run: python3 notes/validate_fixtures.py   (from sage-discourse-prep/)
Exit 0 = all pass. Requires: pyyaml, jsonschema.
"""
import json, glob, sys, yaml
from jsonschema import Draft202012Validator, RefResolver

SPEC = "contracts/mechanisms.openapi.yaml"
FIXTURES = "contracts/fixtures/mechanisms/*.json"
FIXTURE_OP = {
    "judge": "judge", "intake_gate": "intakeGate", "intake_distill": "intakeDistill",
    "intake_decide": "intakeDecide", "confidence": "confidence",
    "edits_classify": "editsClassify", "health": "health",
}

def main():
    spec = yaml.safe_load(open(SPEC))
    schemas = spec["components"]["schemas"]
    resp, req = {}, {}
    for _p, ops in spec["paths"].items():
        for _m, op in ops.items():
            c = op.get("responses", {}).get("200", {}).get("content", {}).get("application/json", {})
            resp[op["operationId"]] = c.get("schema")
            rb = op.get("requestBody", {}).get("content", {}).get("application/json", {})
            req[op["operationId"]] = rb.get("schema")

    def mk(schema):
        return Draft202012Validator(schema, resolver=RefResolver.from_schema({"components": {"schemas": schemas}}))

    total = errs = 0
    for f in sorted(glob.glob(FIXTURES)):
        key = f.split("/")[-1][:-5]
        if key == "README":
            continue
        op = FIXTURE_OP[key]
        for case in json.load(open(f)):
            total += 1
            if resp[op]:
                for e in mk(resp[op]).iter_errors(case["response"]):
                    errs += 1; print(f"[RESP] {key}/{case['name']}: {e.message} at {list(e.path)}")
            if req.get(op) and case.get("request"):
                for e in mk(req[op]).iter_errors(case["request"]):
                    errs += 1; print(f"[REQ] {key}/{case['name']}: {e.message} at {list(e.path)}")
    print(f"{total} fixtures · {errs} errors")
    sys.exit(1 if errs else 0)

if __name__ == "__main__":
    main()
