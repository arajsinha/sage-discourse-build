#!/usr/bin/env bash
# Create the sage-aicore Kyma Secret in sage-dev from the AI Core creds in
# `OKF Stack Overflow/.env`. The mechanisms Deployment reads it via envFrom.
#
# CRITICAL: strips inline '# comment' trailers — AICORE_ORCH_DEPLOYMENT in the .env
# has one, which makes AI Core return 404 "Deployment not found" if it leaks in.
# Also uses the okf_key JSON blob's clientid/clientsecret/url (the working creds).
# Never prints secret values. NO email.
#
# Usage: ENV_FILE="/path/to/OKF Stack Overflow/.env" bash 90-create-aicore-secret.sh
set -euo pipefail
ENV_FILE="${ENV_FILE:?set ENV_FILE to the OKF .env path}"
NS="${NS:-sage-dev}"

# pull the values (inline comments stripped), including from the okf_key JSON blob
eval "$(python3 -I - "$ENV_FILE" <<'PY'
import sys, re, json
env={}
raw=open(sys.argv[1]).read()
for line in raw.splitlines():
    m=re.match(r'^([A-Za-z0-9_]+)=(.*)$', line)
    if m: env[m.group(1)]=m.group(2).split('#',1)[0].strip().strip('"')
# okf_key JSON holds the working clientid/clientsecret/auth url
i=raw.find('okf_key='); tail=raw[i+len('okf_key='):]; a=tail.find('{'); depth=0; end=-1
for j,ch in enumerate(tail[a:],start=a):
    if ch=='{': depth+=1
    elif ch=='}':
        depth-=1
        if depth==0: end=j; break
okf=json.loads(tail[a:end+1])
out={
  "AICORE_CLIENT_ID": okf["clientid"],
  "AICORE_CLIENT_SECRET": okf["clientsecret"],
  "AICORE_AUTH_URL": okf["url"],
  "AICORE_API_URL": env["AICORE_API_URL"],
  "AICORE_ORCH_DEPLOYMENT": env["AICORE_ORCH_DEPLOYMENT"],  # already comment-stripped above
  "AICORE_RESOURCE_GROUP": env.get("AICORE_RESOURCE_GROUP","default") or "default",
}
# emit as shell vars (values single-quoted; never echoed by the script)
for k,v in out.items():
    print(f"{k}='{v}'")
PY
)"

kubectl -n "$NS" create secret generic sage-aicore \
  --from-literal=AICORE_CLIENT_ID="$AICORE_CLIENT_ID" \
  --from-literal=AICORE_CLIENT_SECRET="$AICORE_CLIENT_SECRET" \
  --from-literal=AICORE_AUTH_URL="$AICORE_AUTH_URL" \
  --from-literal=AICORE_API_URL="$AICORE_API_URL" \
  --from-literal=AICORE_ORCH_DEPLOYMENT="$AICORE_ORCH_DEPLOYMENT" \
  --from-literal=AICORE_RESOURCE_GROUP="$AICORE_RESOURCE_GROUP" \
  --dry-run=client -o yaml | kubectl -n "$NS" apply -f -
echo "sage-aicore secret applied to $NS (values not printed)"
