#!/usr/bin/env bash
set -euo pipefail

DIRNAME=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
cd "$DIRNAME"

if ! command -v helmfile >/dev/null 2>&1; then
  echo "helmfile is required but was not found." >&2
  exit 127
fi

helmfile repos
helmfile apply

# Get grafana admin password
# kubectl get secret --namespace system-monitor grafana -o jsonpath="{.data.admin-password}" | base64 --decode ; echo

# Get jenkins admin password
# kubectl exec --namespace jenkins -it svc/jenkins -c jenkins -- /bin/cat /run/secrets/additional/chart-admin-password && echo
