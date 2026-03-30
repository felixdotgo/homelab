#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROVISION_DIR="$(dirname "$SCRIPT_DIR")"

source "$PROVISION_DIR/../setup/bash-scripts/colors.sh"

# --- Configuration ---
UBUNTU_VERSION="${UBUNTU_VERSION:-22.04.5}"
UBUNTU_ISO="ubuntu-${UBUNTU_VERSION}-live-server-amd64.iso"
UBUNTU_URL="https://releases.ubuntu.com/${UBUNTU_VERSION}/${UBUNTU_ISO}"

# Set LOCAL_ISO to use an existing ISO file instead of downloading
# Example: LOCAL_ISO=/path/to/ubuntu-22.04.5-live-server-amd64.iso
LOCAL_ISO="${LOCAL_ISO:-}"

TFTP_ROOT="/srv/tftp"
HTTP_ROOT="/srv/autoinstall"
ISO_DIR="/srv/iso"
HTTP_PORT=3003

# --- Install dependencies ---
blue "Installing dnsmasq and dependencies..."
sudo apt-get update -qq
sudo apt-get install -y -qq dnsmasq pxelinux syslinux-common p7zip-full avahi-utils

# --- Stop dnsmasq if running (to reconfigure) ---
sudo systemctl stop dnsmasq 2>/dev/null || true

# --- Prepare Ubuntu ISO ---
sudo mkdir -p "$ISO_DIR"
if [ -n "$LOCAL_ISO" ]; then
  # Use local ISO file
  if [ ! -f "$LOCAL_ISO" ]; then
    red "Local ISO not found: $LOCAL_ISO"
    exit 1
  fi
  blue "Using local ISO: $LOCAL_ISO"
  sudo cp "$LOCAL_ISO" "$ISO_DIR/$UBUNTU_ISO"
elif [ ! -f "$ISO_DIR/$UBUNTU_ISO" ]; then
  blue "Downloading Ubuntu Server $UBUNTU_VERSION ISO..."
  sudo wget -q --show-progress -O "$ISO_DIR/$UBUNTU_ISO" "$UBUNTU_URL"
else
  green "Ubuntu ISO already exists at $ISO_DIR/$UBUNTU_ISO"
fi

# --- Extract boot files from ISO ---
blue "Extracting boot files from ISO..."
sudo mkdir -p "$TFTP_ROOT/ubuntu"
MOUNT_DIR=$(mktemp -d)
sudo mount -o loop "$ISO_DIR/$UBUNTU_ISO" "$MOUNT_DIR"
sudo cp "$MOUNT_DIR/casper/vmlinuz" "$TFTP_ROOT/ubuntu/"
sudo cp "$MOUNT_DIR/casper/initrd" "$TFTP_ROOT/ubuntu/"
sudo umount "$MOUNT_DIR"
rmdir "$MOUNT_DIR"

# --- Setup TFTP boot files ---
blue "Setting up TFTP boot files..."
sudo mkdir -p "$TFTP_ROOT/pxelinux.cfg"
sudo cp /usr/lib/PXELINUX/pxelinux.0 "$TFTP_ROOT/"
sudo cp /usr/lib/syslinux/modules/bios/{ldlinux.c32,libcom32.c32,libutil.c32,menu.c32} "$TFTP_ROOT/"

# Detect master node IP
HOST_IP=$(ip a | grep "inet " | grep -v "127.0.0.1" | awk -F " " '{print $2}' | awk -F "/" '{print $1}' | head -n1)

# --- Create PXE boot menu ---
sudo tee "$TFTP_ROOT/pxelinux.cfg/default" > /dev/null <<EOF
DEFAULT menu.c32
PROMPT 0
TIMEOUT 300

MENU TITLE Homelab PXE Boot Menu

LABEL ubuntu-autoinstall
  MENU LABEL ^Install Ubuntu Server (autoinstall)
  KERNEL ubuntu/vmlinuz
  INITRD ubuntu/initrd
  APPEND root=/dev/ram0 ramdisk_size=1500000 ip=dhcp url=http://${HOST_IP}:${HTTP_PORT}/iso/${UBUNTU_ISO} autoinstall ds=nocloud-net;s=http://${HOST_IP}:${HTTP_PORT}/autoinstall/

LABEL local
  MENU LABEL ^Boot from local disk
  LOCALBOOT 0
EOF

# --- Setup HTTP server for autoinstall files ---
blue "Setting up HTTP server directory..."
sudo mkdir -p "$HTTP_ROOT/autoinstall" "$HTTP_ROOT/iso"

# Copy autoinstall configs
sudo cp "$PROVISION_DIR/autoinstall/user-data" "$HTTP_ROOT/autoinstall/"
sudo cp "$PROVISION_DIR/autoinstall/meta-data" "$HTTP_ROOT/autoinstall/"

# Symlink ISO for HTTP serving
sudo ln -sf "$ISO_DIR/$UBUNTU_ISO" "$HTTP_ROOT/iso/$UBUNTU_ISO"

# --- Configure dnsmasq ---
blue "Configuring dnsmasq..."
sudo cp "$SCRIPT_DIR/dnsmasq.conf" /etc/dnsmasq.d/pxe.conf

# --- Start services ---
blue "Starting dnsmasq..."
sudo systemctl enable dnsmasq
sudo systemctl restart dnsmasq

# --- Start HTTP server ---
blue "Starting HTTP server on port $HTTP_PORT..."
# Kill existing autoinstall HTTP server if running
sudo pkill -f "python3 -m http.server $HTTP_PORT" 2>/dev/null || true

cd "$HTTP_ROOT"
sudo nohup python3 -m http.server "$HTTP_PORT" --directory "$HTTP_ROOT" > /var/log/autoinstall-http.log 2>&1 &

green "=== PXE Boot Server Setup Complete ==="
green "Master node IP: $HOST_IP"
green "TFTP root: $TFTP_ROOT"
green "HTTP server: http://$HOST_IP:$HTTP_PORT"
green ""
green "Next steps:"
green "  1. Edit provisioning/autoinstall/user-data with your SSH key and password"
green "  2. Edit provisioning/pxe/dnsmasq.conf — set 'interface' to your NIC name"
green "  3. Set new PC to boot from network (PXE) in BIOS"
green "  4. Power on the new PC — it will auto-install Ubuntu"
green "  5. After reboot, discover the node: make discover"
green "  6. Provision the node: make add-node IP=<node-ip>"
