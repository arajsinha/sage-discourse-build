"""AI Core orchestration client — token cache + /completion call.

Ported from sap_cq_ext/retrieval/judge.py (_aicore_token, _call_orch), keeping the
timeout/retry behaviour. Blocking (urllib); callers invoke via asyncio.to_thread.
"""
from __future__ import annotations

import json
import time
import urllib.request

from .settings import settings

_TOK: dict = {"tok": None, "exp": 0.0}


def _token() -> str:
    s = settings()
    if _TOK["tok"] and time.time() < _TOK["exp"] - 60:
        return _TOK["tok"]
    data = (
        f"grant_type=client_credentials&client_id={s.aicore_client_id}"
        f"&client_secret={s.aicore_client_secret}"
    ).encode()
    rq = urllib.request.Request(
        s.aicore_auth_url + "/oauth/token",
        data=data,
        method="POST",
        headers={"content-type": "application/x-www-form-urlencoded"},
    )
    d = json.loads(urllib.request.urlopen(rq, timeout=60).read())
    _TOK["tok"] = d["access_token"]
    _TOK["exp"] = time.time() + d.get("expires_in", 3600)
    return _TOK["tok"]


def call_orch(prompt: str, system: str, max_tokens: int = 0) -> str:
    """Call AI Core orchestration /completion and return the message text. Retries 5x."""
    s = settings()
    mp: dict = {} if max_tokens == 0 else {"max_tokens": max_tokens}
    url = s.aicore_api_url + f"/v2/inference/deployments/{s.aicore_orch_deployment}/completion"
    body = json.dumps(
        {
            "orchestration_config": {
                "module_configurations": {
                    "llm_module_config": {"model_name": s.orch_model, "model_params": mp},
                    "templating_module_config": {
                        "template": [
                            {"role": "system", "content": system.replace("{", "{{").replace("}", "}}")},
                            {"role": "user", "content": "{{?q}}"},
                        ]
                    },
                }
            },
            "input_params": {"q": prompt},
        }
    ).encode()
    err: Exception | None = None
    for attempt in range(5):
        try:
            rq = urllib.request.Request(
                url,
                data=body,
                method="POST",
                headers={
                    "content-type": "application/json",
                    "authorization": f"Bearer {_token()}",
                    "ai-resource-group": s.aicore_resource_group,
                },
            )
            d = json.loads(urllib.request.urlopen(rq, timeout=300).read())
            return d.get("orchestration_result", {}).get("choices", [{}])[0].get("message", {}).get("content", "")
        except Exception as e:  # noqa: BLE001
            err = e
            time.sleep(3 * (attempt + 1))
    raise RuntimeError(f"orch call failed: {err}")
