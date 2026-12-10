# Deploy: SAGE mechanisms + embedder to sage-dev (for @I763124 / A)

The discourse-sage plugin derives confidence/freshness via the mechanisms service and
embeds via the embedder. Both need deploying to `sage-dev` on cluster c9ff5e0. HNSW is
already live (pgvector index on sage_knowledge_units — no deploy). NEVER touch `sapq`.

Registry: `ghcr.io/abhissharma21` (your ghcr — you're authed; the agent is not, hence this handoff).
Build on Apple Silicon -> amd64 nodes: use `--platform linux/amd64`.

## 1. Build + push both images
```
export REGISTRY=ghcr.io/abhissharma21

# embedder (from SAGE/embedder/)
docker buildx build --platform linux/amd64 --provenance=false --push \
  -t $REGISTRY/sage-embedder:latest  ~/Developer/SAP\ Partner\ LoB\ NSA/SAGE/embedder

# mechanisms (from the fork's sage/mechanisms/, using deploy/Dockerfile.mechanisms)
docker buildx build --platform linux/amd64 --provenance=false --push \
  -f deploy/Dockerfile.mechanisms -t $REGISTRY/sage-mechanisms:latest  sage/mechanisms
```

## 2. AI Core Secret (strips the inline-comment 404 trap; no email, no printed values)
```
ENV_FILE="$HOME/Developer/SAP Partner LoB NSA/OKF Stack Overflow/.env" \
  bash deploy/90-create-aicore-secret.sh
```

## 3. Apply manifests (templates <REGISTRY>)
```
for f in deploy/10-embedder.yaml deploy/20-mechanisms.yaml; do
  sed "s|<REGISTRY>|$REGISTRY|g" "$f" | kubectl -n sage-dev apply -f -
done
```

## 4. Verify
```
kubectl -n sage-dev rollout status deploy/sage-embedder
kubectl -n sage-dev rollout status deploy/sage-mechanisms
kubectl -n sage-dev exec deploy/sage-mechanisms -- sh -c 'wget -qO- localhost:8090/v1/health'   # -> {"ok":true,...}
# then set the plugin site setting:
#   sage_mechanisms_url = http://sage-mechanisms.sage-dev.svc.cluster.local:8090
```

## Notes
- mechanisms is stateless (no DB); embedder loads bge-small (~1.5Gi, give it the memory limit).
- The plugin fails soft if mechanisms is down (confidence falls back to stored) — so a failed
  mechanisms deploy degrades gracefully, doesn't break the site.
