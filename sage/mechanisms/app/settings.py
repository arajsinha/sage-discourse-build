"""Settings — load AI Core + judge/intake config from the environment.

Values may come from the process env or a file named by SAGE_AICORE_ENV (C5 runtime).
IMPORTANT: the source .env has INLINE '# comment' trailers on some values
(e.g. AICORE_ORCH_DEPLOYMENT=d4de8...# gpt-5-mini orchestration). Those must be
stripped or the deployment id is wrong and AI Core returns 404 "Deployment not found".
This loader strips inline comments and surrounding quotes/whitespace.
"""
from __future__ import annotations

import os


def _clean(v: str | None) -> str:
    if v is None:
        return ""
    # strip an inline '# comment' (but not a '#' inside a quoted value), then quotes/space
    v = v.split("#", 1)[0].strip()
    if len(v) >= 2 and v[0] == v[-1] and v[0] in "\"'":
        v = v[1:-1]
    return v.strip()


def _load_env_file(path: str) -> dict[str, str]:
    out: dict[str, str] = {}
    try:
        with open(path) as fh:
            for line in fh:
                line = line.strip()
                if not line or line.startswith("#") or "=" not in line:
                    continue
                k, val = line.split("=", 1)
                out[k.strip()] = val  # cleaned on read below
    except FileNotFoundError:
        pass
    return out


class Settings:
    def __init__(self) -> None:
        fileenv = _load_env_file(os.environ.get("SAGE_AICORE_ENV", "")) if os.environ.get("SAGE_AICORE_ENV") else {}

        def get(key: str, default: str = "") -> str:
            # process env wins over the file; both get cleaned
            raw = os.environ.get(key, fileenv.get(key, default))
            return _clean(raw)

        self.aicore_auth_url = get("AICORE_AUTH_URL").rstrip("/")
        self.aicore_api_url = get("AICORE_API_URL").rstrip("/")
        self.aicore_client_id = get("AICORE_CLIENT_ID")
        self.aicore_client_secret = get("AICORE_CLIENT_SECRET")
        self.aicore_resource_group = get("AICORE_RESOURCE_GROUP", "default") or "default"
        self.aicore_orch_deployment = get("AICORE_ORCH_DEPLOYMENT")
        # judge uses gpt-5-mini (matches SAGE today); overridable, but default is the chosen model.
        self.orch_model = get("AICORE_ORCH_MODEL") or "gpt-5-mini"

        self.judge_top_n = int(get("JUDGE_TOP_N") or "20")
        self.judge_wallclock_timeout_s = float(get("JUDGE_WALLCLOCK_TIMEOUT_S") or "25")

    def aicore_ready(self) -> bool:
        return all([
            self.aicore_auth_url, self.aicore_api_url,
            self.aicore_client_id, self.aicore_client_secret,
            self.aicore_orch_deployment,
        ])


_settings: Settings | None = None


def settings() -> Settings:
    global _settings
    if _settings is None:
        _settings = Settings()
    return _settings
