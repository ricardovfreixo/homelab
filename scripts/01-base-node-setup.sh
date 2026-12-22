#!/usr/bin/env bash
set -euo pipefail

# Base OS setup for Ubuntu Server 26.04.1 LTS nodes before k3s bootstrap.
# Safe to run on: k3s-master-m700, k3s-gpu-hp, k3s-worker-laptop, cloud-edge-1.
# Usage: sudo ./01-base-node-setup.sh [--hostname <node-name>]

TARGET_HOSTNAME=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --hostname)
      TARGET_HOSTNAME="${2:-}"
      shift 2
      ;;
    *)
      echo "Unknown argument: $1" >&2
      echo "Usage: sudo $0 [--hostname <node-name>]" >&2
      exit 1
      ;;
  esac
done

if [[ "${EUID}" -ne 0 ]]; then
  echo "Please run as root (sudo)." >&2
  exit 1
fi

if [[ -n "${TARGET_HOSTNAME}" ]]; then
  echo "==> Setting hostname to ${TARGET_HOSTNAME}"
  hostnamectl set-hostname "${TARGET_HOSTNAME}"
fi

echo "==> Installing base prerequisites"
apt-get update -y
apt-get install -y \
  ca-certificates \
  curl \
  gnupg \
  htop \
  jq \
  nfs-common \
  open-iscsi

echo "==> Disabling swap (required for predictable Kubernetes scheduling)"
swapoff -a || true
if grep -qE '^[^#].*\sswap\s' /etc/fstab; then
  sed -i.bak -E 's/^([^#].*\sswap\s.*)$/# \1/' /etc/fstab
fi

echo "==> Configuring kernel modules and sysctl for k3s"
cat <<'EOF' >/etc/modules-load.d/k3s.conf
overlay
br_netfilter
EOF

modprobe overlay
modprobe br_netfilter

cat <<'EOF' >/etc/sysctl.d/99-k3s.conf
net.bridge.bridge-nf-call-iptables  = 1
net.bridge.bridge-nf-call-ip6tables = 1
net.ipv4.ip_forward                 = 1
EOF

sysctl --system >/dev/null

if ! command -v tailscale >/dev/null 2>&1; then
  echo "==> Installing Tailscale"
  curl -fsSL https://tailscale.com/install.sh | sh
else
  echo "==> Tailscale already installed"
fi

echo ""
echo "Base setup complete on $(hostname)."
echo "Next: authenticate this node to your Tailscale tailnet:"
echo "  sudo tailscale up --ssh"
