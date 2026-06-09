#!/usr/bin/env bash
set -euo pipefail

DIRNAME=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
cd "$DIRNAME"

for cmd in helmfile kubectl; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "$cmd is required but was not found." >&2
    exit 127
  fi
done

helmfile repos
helmfile apply
kubectl apply -k .
