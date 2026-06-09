#!/usr/bin/env bash
set -euo pipefail

DIRNAME=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
REPO_ROOT=$(cd "$DIRNAME/.." && pwd)

source "$DIRNAME/bash-scripts/colors.sh"
source "$DIRNAME/k3s.env"
cd "$REPO_ROOT"
source "$DIRNAME/bash-scripts/parse_env.sh"

for cmd in curl; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    red "$cmd is required but was not found."
    exit 1
  fi
done

: "${K3S_URL:?K3S_URL is required in .env}"
: "${K3S_TOKEN:?K3S_TOKEN is required in .env}"

curl -sfL https://get.k3s.io | INSTALL_K3S_VERSION="$K3S_VERSION" K3S_URL="$K3S_URL" K3S_TOKEN="$K3S_TOKEN" sh -
