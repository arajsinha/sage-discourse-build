#!/usr/bin/env bash
# Fast image build: shallow clone of one branch (small context, no local junk), built on an
# amd64 BuildKit pod in Kyma (no emulation), layer cache kept in the registry.
# Usage: IMAGE=ghcr.io/<you>/sage-discourse deploy/build.sh [branch]   (default: main)
set -euo pipefail
BRANCH="${1:-main}"
IMAGE="${IMAGE:?set IMAGE, e.g. ghcr.io/abhissharma21/sage-discourse}"
BUILDER="sage-kyma"
REPO_ROOT="$(git rev-parse --show-toplevel)"

git -C "$REPO_ROOT" fetch -q origin "$BRANCH"
WORK="$(mktemp -d)"; trap 'rm -rf "$WORK"' EXIT
git clone -q --depth 1 --no-tags --branch "$BRANCH" "$(git -C "$REPO_ROOT" remote get-url origin)" "$WORK/src"
SHA="$(git -C "$WORK/src" rev-parse --short=12 HEAD)"
echo "Building $IMAGE:$SHA from $BRANCH"

if ! docker buildx ls --format '{{.Name}}' 2>/dev/null | grep -qx "$BUILDER"; then
  docker buildx create --name "$BUILDER" --driver kubernetes \
    --driver-opt namespace=sage-build,replicas=1,requests.cpu=2,requests.memory=6Gi,limits.memory=10Gi \
    --platform linux/amd64 --bootstrap
fi

docker buildx build --builder "$BUILDER" --platform linux/amd64 \
  -f "$WORK/src/deploy/Dockerfile" \
  --cache-from "type=registry,ref=$IMAGE:buildcache" \
  --cache-to "type=registry,ref=$IMAGE:buildcache,mode=max" \
  -t "$IMAGE:$SHA" --push "$WORK/src"

echo "$IMAGE:$SHA"
