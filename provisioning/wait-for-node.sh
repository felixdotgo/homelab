#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
source "$SCRIPT_DIR/../setup/bash-scripts/colors.sh"

NODE="${1:-}"
SSH_USER="${2:-felix}"
TIMEOUT="${3:-600}"
INTERVAL=10

if [ -z "$NODE" ]; then
  red "Usage: $0 <node-ip-or-hostname> [ssh-user] [timeout-seconds]"
  red ""
  red "Examples:"
  red "  $0 192.168.1.100"
  red "  $0 k3s-worker.local"
  exit 1
fi

# If a .local hostname is given, try to resolve it via mDNS
NODE_IP="$NODE"
if [[ "$NODE" == *.local ]]; then
  blue "Resolving $NODE via mDNS..."
  RESOLVED=""
  ELAPSED=0
  while [ "$ELAPSED" -lt "$TIMEOUT" ]; do
    RESOLVED=$(avahi-resolve-host-name -4 "$NODE" 2>/dev/null | awk '{print $2}' || true)
    if [ -n "$RESOLVED" ]; then
      green "Resolved $NODE → $RESOLVED"
      NODE_IP="$RESOLVED"
      break
    fi
    sleep "$INTERVAL"
    ELAPSED=$((ELAPSED + INTERVAL))
    echo "  Resolving... (${ELAPSED}s / ${TIMEOUT}s)"
  done

  if [ -z "$RESOLVED" ]; then
    red "Could not resolve $NODE via mDNS within ${TIMEOUT}s"
    exit 1
  fi
fi

blue "Waiting for SSH on $NODE_IP (timeout: ${TIMEOUT}s)..."

ELAPSED=0
while [ "$ELAPSED" -lt "$TIMEOUT" ]; do
  if ssh -o ConnectTimeout=5 -o StrictHostKeyChecking=no -o BatchMode=yes "$SSH_USER@$NODE_IP" "echo ok" &>/dev/null; then
    green "Node $NODE_IP is ready!"
    echo "$NODE_IP"
    exit 0
  fi
  sleep "$INTERVAL"
  ELAPSED=$((ELAPSED + INTERVAL))
  echo "  Waiting... (${ELAPSED}s / ${TIMEOUT}s)"
done

red "Timeout: node $NODE_IP did not become available within ${TIMEOUT}s"
exit 1
