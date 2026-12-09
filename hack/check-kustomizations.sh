#!/usr/bin/env bash
set -euo pipefail
status=0
for dir in "$@"; do
  for f in "$dir"/*.yaml; do
    [ -e "$f" ] || continue
    base=$(basename "$f")
    [ "$base" = kustomization.yaml ] && continue
    if ! awk -v name="$base" '$1 == "-" && $2 == name { found=1 } END { exit !found }' "$dir/kustomization.yaml"; then
      echo "unlisted manifest: $f" >&2
      status=1
    fi
  done
done
exit "$status"
