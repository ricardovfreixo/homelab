#!/usr/bin/env bash
set -euo pipefail

# Join a worker node to the k3s cluster over Tailscale.
# Usage:
#   sudo K3S_TOKEN="<token>" ./04-join-k3s-worker.sh --master-ip <TS_IP> --role <gpu|monitoring|cloud>

MASTER_IP=""
ROLE=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --master-ip)
      MASTER_IP="${2:-}"
      shift 2
      ;;
    --role)
      ROLE="${2:-}"
      shift 2
      ;;
    *)
      echo "Unknown argument: $1" >&2
      exit 1
      ;;
  esac
done

if [[ "${EUID}" -ne 0 ]]; then
  echo "Please run as root (sudo)." >&2
  exit 1
fi

if [[ -z "${MASTER_IP}" || -z "${K3S_TOKEN:-}" ]]; then
  echo "Usage: sudo K3S_TOKEN='<token>' $0 --master-ip <MASTER_TS_IP> --role <gpu|monitoring|cloud>" >&2
  exit 1
fi

TS_IP="$(tailscale ip -4 | head -n1)"
if [[ -z "${TS_IP}" ]]; then
  echo "Could not detect Tailscale IPv4. Run 'sudo tailscale up --ssh' first." >&2
  exit 1
fi

NODE_LABEL_ARGS=""
case "${ROLE}" in
  gpu)
    NODE_LABEL_ARGS="--node-label=gpu=nvidia"
    ;;
  monitoring)
    NODE_LABEL_ARGS="--node-label=role=monitoring"
    ;;
  cloud)
    NODE_LABEL_ARGS="--node-label=zone=cloud"
    ;;
  "")
    ;;
  *)
    echo "Invalid --role '${ROLE}'. Expected: gpu, monitoring, or cloud." >&2
    exit 1
    ;;
esac

echo "==> Joining k3s cluster at https://${MASTER_IP}:6443 from Tailscale IP ${TS_IP} (role=${ROLE:-none})"

curl -sfL https://get.k3s.io | \
  K3S_URL="https://${MASTER_IP}:6443" \
  K3S_TOKEN="${K3S_TOKEN}" \
  INSTALL_K3S_EXEC="agent \
    --node-ip=${TS_IP} \
    --flannel-iface=tailscale0 \
    ${NODE_LABEL_ARGS}" sh -

echo "==> Worker joined. Verify from master or workstation with: kubectl get nodes --show-labels"
