#!/usr/bin/env bash
# Local mirror of .github/workflows/sage-ownership-guard.yml: fail if any file
# outside SAGE-owned paths changed since the pinned upstream (sage/UPSTREAM).
# Run before opening a PR into main.
set -euo pipefail

cd "$(git rev-parse --show-toplevel)"

UPSTREAM=$(tr -d '[:space:]' < sage/UPSTREAM)

if ! git cat-file -e "$UPSTREAM^{commit}" 2>/dev/null; then
  echo "ERROR: sage/UPSTREAM commit $UPSTREAM not found in repo." >&2
  exit 1
fi
if ! git merge-base --is-ancestor "$UPSTREAM" HEAD; then
  echo "ERROR: sage/UPSTREAM $UPSTREAM is not an ancestor of HEAD." >&2
  exit 1
fi

core=$(git diff --no-renames --name-only "$UPSTREAM" HEAD \
  | grep -vE '^(contracts/|deploy/|sage/|plugins/discourse-sage/|themes/sage-[^/]+/|\.github/workflows/sage-[^/]+$|\.github/CODEOWNERS$|IMPLEMENTATION\.md$|\.gitignore$)' \
  || true)
if [ -n "$core" ]; then
  echo "ERROR: changes Discourse core (no owner). Core only changes via upstream merge." >&2
  echo "$core" | sed 's/^/  core: /' >&2
  exit 1
fi

gi=$(git diff --no-renames -U0 "$UPSTREAM" HEAD -- .gitignore \
  | grep -E '^[+-]' | grep -vE '^(\+\+\+ |--- )' || true)
allowed=$(printf '%s\n' '+' \
  '+# SAGE plugin is tracked in this fork (overrides /plugins/*)' \
  '+!/plugins/discourse-sage/')
if [ -n "$gi" ] && [ "$gi" != "$allowed" ]; then
  echo "ERROR: .gitignore may only add the SAGE plugin un-ignore block." >&2
  echo "$gi" | sed 's/^/  .gitignore: /' >&2
  exit 1
fi

echo "OK: Discourse core matches upstream $UPSTREAM (plus the allowed .gitignore block)."
