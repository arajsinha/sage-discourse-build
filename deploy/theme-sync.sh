#!/usr/bin/env bash
# Push the current themes/sage-forum folder into the running sage-dev pod and
# re-import it in place — the theme keeps its id and any admin-side settings.
# Takes seconds. Use for theme-only changes; anything else needs build.sh + deploy.sh.
set -euo pipefail
NS=sage-dev
POD="$(kubectl -n "$NS" get pod -l app=sage-discourse,component=web -o jsonpath='{.items[0].metadata.name}')"
kubectl -n "$NS" exec "$POD" -- rm -rf /tmp/sage-forum
kubectl -n "$NS" cp themes/sage-forum "$POD:/tmp/sage-forum"
kubectl -n "$NS" cp deploy/import-theme.rb "$POD:/tmp/import-theme.rb"
kubectl -n "$NS" exec "$POD" -- bin/rails runner /tmp/import-theme.rb
