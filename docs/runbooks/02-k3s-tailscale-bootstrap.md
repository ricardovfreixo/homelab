# Runbook 02: Bootstrapping `k3s` Over Tailscale (With Hetzner Edge Safety)

This runbook initializes the 4-node `k3s` cluster over the Tailscale WireGuard interface (`tailscale0`) while keeping the existing website on `cloud-edge-1` (Hetzner VPS) untouched.

---

## 1. Pre-Flight Check on Hetzner (`cloud-edge-1`)

Record which service currently owns ports `80` and `443` before installing `k3s`:

```bash
sudo ss -tulpn | grep -E ':80\b|:443\b'
```

**Why `--disable=traefik` is mandatory:**
By default, `k3s` deploys Traefik as a `DaemonSet` / `LoadBalancer` binding ports `80` and `443` on every node. Disabling Traefik ensures `k3s` never touches `80/443` on `cloud-edge-1`.

---

## 2. Bootstrap Control Plane (`k3s-master-m700`)

On `k3s-master-m700`:

```bash
sudo ./scripts/03-bootstrap-k3s-master.sh
```

Note the **Master Tailscale IP** and **Node Token** printed at the end.

---

## 3. Join Worker Nodes

Run `scripts/04-join-k3s-worker.sh` on each worker using the Master Tailscale IP (`<MASTER_TS_IP>`) and token (`<TOKEN>`):

| Node | Role Flag | Command |
| :--- | :--- | :--- |
| `k3s-gpu-hp` | `gpu` | `sudo K3S_TOKEN="<TOKEN>" ./scripts/04-join-k3s-worker.sh --master-ip <MASTER_TS_IP> --role gpu` |
| `k3s-worker-laptop` | `monitoring` | `sudo K3S_TOKEN="<TOKEN>" ./scripts/04-join-k3s-worker.sh --master-ip <MASTER_TS_IP> --role monitoring` |
| `cloud-edge-1` | `cloud` | `sudo K3S_TOKEN="<TOKEN>" ./scripts/04-join-k3s-worker.sh --master-ip <MASTER_TS_IP> --role cloud` |

---

## 4. Configure `kubectl` on Main Desktop

From your **Main Desktop**:

```bash
mkdir -p ~/.kube
scp <user>@<MASTER_TS_IP>:/etc/rancher/k3s/k3s.yaml ~/.kube/config
sed -i 's/127.0.0.1/<MASTER_TS_IP>/g' ~/.kube/config
chmod 600 ~/.kube/config
```

Verify all 4 nodes are `Ready` and using Tailscale IPs (`100.x.y.z`):

```bash
kubectl get nodes -o wide --show-labels
```

---

## 5. Post-Join Hetzner Verification

On `cloud-edge-1`, confirm ports `80/443` are still owned by your existing web server and your live website responds normally:

```bash
sudo ss -tulpn | grep -E ':80\b|:443\b'
curl -I http://localhost
```
