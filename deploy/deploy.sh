#!/usr/bin/env bash
# Roll sage-dev onto an image: run migrations as a Job with the new image, then update web.
# Usage: deploy/deploy.sh <image:tag>
# Theme install is OFF by default. Only once the SAGE Forum theme is approved and merged:
#   INSTALL_THEME=1 deploy/deploy.sh <image:tag>
set -euo pipefail
IMG="${1:?image:tag}"
NS=sage-dev
JOB="sage-migrate-$(date +%s)"
kubectl -n "$NS" get job sage-discourse-migrate -o json \
  | jq --arg img "$IMG" --arg name "$JOB" '
      .metadata = {name: $name, namespace: .metadata.namespace}
      | del(.spec.selector, .spec.template.metadata.labels["controller-uid"],
            .spec.template.metadata.labels["batch.kubernetes.io/controller-uid"],
            .spec.template.metadata.labels["batch.kubernetes.io/job-name"],
            .spec.template.metadata.labels["job-name"], .status)
      | .spec.template.spec.containers[0].image = $img' \
  | kubectl apply -f -
kubectl -n "$NS" wait --for=condition=complete "job/$JOB" --timeout=20m
kubectl -n "$NS" set image deploy/sage-discourse-web "*=$IMG"
kubectl -n "$NS" rollout status deploy/sage-discourse-web --timeout=15m
if [ "${INSTALL_THEME:-0}" = "1" ]; then
  kubectl -n "$NS" exec deploy/sage-discourse-web -- bin/rails runner sage/ops/install_theme.rb
else
  echo "Theme install skipped (set INSTALL_THEME=1 once the SAGE Forum theme is approved)."
fi
