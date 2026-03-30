#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
source "$SCRIPT_DIR/../setup/bash-scripts/colors.sh"

LEASE_FILE="/var/lib/misc/dnsmasq.leases"
HOSTNAME_FILTER="${1:-k3s-}"

blue "=== Node Discovery ==="
echo ""

# Method 1: Check dnsmasq DHCP leases
blue "[DHCP Leases] from $LEASE_FILE"
if [ -f "$LEASE_FILE" ]; then
  if [ -n "$HOSTNAME_FILTER" ]; then
    MATCHES=$(grep "$HOSTNAME_FILTER" "$LEASE_FILE" 2>/dev/null || true)
  else
    MATCHES=$(cat "$LEASE_FILE")
  fi

  if [ -n "$MATCHES" ]; then
    printf "  %-18s %-15s %-20s\n" "MAC Address" "IP Address" "Hostname"
    printf "  %-18s %-15s %-20s\n" "-----------" "----------" "--------"
    while read -r _timestamp mac ip hostname _id; do
      printf "  %-18s %-15s %-20s\n" "$mac" "$ip" "$hostname"
    done <<< "$MATCHES"
  else
    echo "  No nodes matching '$HOSTNAME_FILTER' found in DHCP leases."
  fi
else
  echo "  Lease file not found. Is dnsmasq running?"
fi

echo ""

# Method 2: mDNS / Avahi discovery
blue "[mDNS Discovery] scanning for .local hosts..."
if command -v avahi-browse &>/dev/null; then
  # Browse for SSH services (nodes with avahi + sshd will advertise _ssh._tcp)
  AVAHI_RESULTS=$(avahi-browse -tpr _ssh._tcp 2>/dev/null | grep "^=" | grep "IPv4" || true)
  if [ -n "$AVAHI_RESULTS" ]; then
    printf "  %-25s %-15s\n" "Hostname" "IP Address"
    printf "  %-25s %-15s\n" "--------" "----------"
    while IFS=';' read -r _ _ _ _ hostname _ ip _ _; do
      if [ -n "$HOSTNAME_FILTER" ] && [[ "$hostname" != *"$HOSTNAME_FILTER"* ]]; then
        continue
      fi
      printf "  %-25s %-15s\n" "$hostname" "$ip"
    done <<< "$AVAHI_RESULTS"
  else
    echo "  No SSH-capable nodes found via mDNS."
  fi
else
  echo "  avahi-browse not installed. Install with: sudo apt install avahi-utils"
fi

echo ""

# Method 3: ARP scan on local network
blue "[ARP Table] recent network neighbors"
printf "  %-15s %-18s\n" "IP Address" "MAC Address"
printf "  %-15s %-18s\n" "----------" "-----------"
ip neigh show | grep -v "FAILED" | while read -r ip _ _ _ mac _ state; do
  printf "  %-15s %-18s (%s)\n" "$ip" "$mac" "$state"
done

echo ""
green "Tip: After finding the node IP, run:"
green "  make add-node IP=<node-ip>"
