#!/usr/bin/env bash
set -euo pipefail

DIRNAME=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)

source "$DIRNAME/bash-scripts/colors.sh"
source "$DIRNAME/k3s.env"

for cmd in curl sudo sed; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    red "$cmd is required but was not found."
    exit 1
  fi
done

UNAMECHK=$(uname)
HOST_IP=""

if [[ $UNAMECHK == "Darwin" ]]; then
  if ! command -v ifconfig >/dev/null 2>&1; then
    red "ifconfig is required but was not found."
    exit 1
  fi
  HOST_IP=$(ifconfig | grep "inet " | grep -v  "127.0.0.1" | awk -F " " '{print $2}' | head -n1)
else
  if ! command -v ip >/dev/null 2>&1; then
    red "ip is required but was not found."
    exit 1
  fi
  HOST_IP=$(ip a | grep "inet " | grep -v  "127.0.0.1" | awk -F " " '{print $2}' | awk -F "/" '{print $1}' | head -n1)
fi

if [[ -z "$HOST_IP" ]]; then
  red "Could not detect host IP address."
  exit 1
fi

blue "Host IP: $HOST_IP"

if ! command -v helm >/dev/null 2>&1; then
  red "helm is not installed. Installing now..."
  curl -sfL https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | sh
fi


curl -sfL https://get.k3s.io | INSTALL_K3S_VERSION="$K3S_VERSION" INSTALL_K3S_EXEC="server" sh -

blue "Generate kube_config file (root permission required)"
sudo cp /etc/rancher/k3s/k3s.yaml ./kube_config
sudo chown -R "$USER:$USER" kube_config
chmod 644 kube_config
if [[ $UNAMECHK == "Darwin" ]]; then
  sed -i '' "s/127.0.0.1/$HOST_IP/g" kube_config
else
  sed -i "s/127.0.0.1/$HOST_IP/g" kube_config
fi
