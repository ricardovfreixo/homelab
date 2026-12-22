#!/usr/bin/env bash
set -euo pipefail

# Bootstrap k3s control plane on k3s-master-m700 over Tailscale.
# Critical: --disable=traefik prevents port 80/443 conflicts on Hetzner cloud-edge-1.
# Usage: sudo ./03-bootstrap-k3s-master.sh

if [[ "${EUID}" -ne 0 ]]; then
  echo "Please run as root (sudo)." >&2
  exit 1
fi

if ! command -v tailscale >/dev/null 2>&1; then
  echo "Tailscale is not installed. Run 01-base-node-setup.sh first." >&2
  exit 1
fi

TS_IP="$(tailscale ip -4 | head -n1)"
if [[ -z "${TS_IP}" ]]; then
  echo "Could not detect Tailscale IPv4. Run 'sudo tailscale up --ssh' first." >&2
  exit 1
fi

echo "==> Bootstrapping k3s control plane on Tailscale IP: ${TS_IP}"

curl -sfL https://get.k3s.io | INSTALL_K3S_EXEC="server \
  --disable=traefik \
  --node-ip=${TS_IP} \
  --advertise-address=${TS_IP} \
  --tls-san=${TS_IP} \
  --flannel-iface=tailscale0 \
  --write-kubeconfig-mode=644" sh -

echo "==> Waiting for node to register"
kubectl get nodes -o wide

echo ""
echo "Control plane ready!"
echo "Master URL: https://${TS_IP}:6443"
echo "Node Token: $(cat /var/lib/rancher/k3s/server/node-token)"
echo ""
echo "To configure kubectl on your Main Desktop:"
echo "  scp ${SUDO_USER:-$USER}@${TS_IP}:/etc/rancher/k3s/k3s.yaml ~/.kube/config"
echo "  sed -i 's/127.0.0.1/${TS_IP}/g' ~/.kube/config"
