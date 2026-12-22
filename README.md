# Hybrid-Cloud Bare-Metal AI Infrastructure (`k3s` + Terraform + Tailscale)

A production-style, self-hosted AI infrastructure platform spanning on-premise bare-metal hardware and a cloud edge node. Provisioned reproducibly with **Terraform**, orchestrated with **Kubernetes (`k3s`)** and **ArgoCD**, and connected over an encrypted **Tailscale** mesh network.

> **Goal:** Run local Large Language Models (LLMs), S3-compatible object storage, full-stack observability, and hardware-accelerated Edge Text-to-Speech (TTS) alerting without relying on expensive managed cloud GPU clusters.

---

## Architecture Overview

External traffic enters through a cloud ingress gateway on **Hetzner** (preserving existing hosted web services) and routes securely over **Tailscale** to on-premise compute and GPU nodes.

```mermaid
flowchart TB
    Internet((Internet Users / Webhooks))
    
    subgraph Cloud["Cloud Edge (Hetzner VPS)"]
        ReverseProxy["Reverse Proxy (Port 80/443)<br/>Existing Website + AI Ingress"]
        CloudNode["k3s Worker: cloud-edge-1"]
    end

    subgraph VPN["Encrypted Mesh Overlay (Tailscale)"]
        TS(("Tailscale WireGuard Mesh"))
    end

    subgraph Home["On-Premises Bare-Metal Cluster"]
        subgraph Master["Lenovo ThinkCentre M700 (k3s-master-m700)"]
            K3sMaster["k3s Control Plane"]
            MinIO["MinIO (S3 Model Registry)"]
            ArgoCD["ArgoCD (GitOps)"]
            PiperTTS["Piper TTS Pod (/dev/snd)"]
            Speaker[("Physical Speakers")]
        end

        subgraph GPUNode["HP Pavilion (k3s-gpu-hp)"]
            GPUOp["NVIDIA GPU Operator"]
            LLM["LLM Inference Server<br/>(GTX 1050 2GB CUDA)"]
            HDD[("/mnt/models 1TB HDD")]
        end

        subgraph WorkerNode["Ryzen 7 Laptop (k3s-worker-laptop)"]
            Prom["Prometheus & Alertmanager"]
            Grafana["Grafana Dashboards"]
            APIGateway["FastAPI AI Gateway"]
        end
    end

    Dev["Admin Workstation<br/>(Ryzen 9 / 64GB RAM)"]

    Internet --> ReverseProxy
    ReverseProxy --> CloudNode
    CloudNode <--> TS
    TS <--> K3sMaster
    TS <--> GPUOp
    TS <--> Prom
    Dev -.->|"Terraform / kubectl / SSH"| TS
    LLM --- HDD
    Prom -->|"Webhook Alert"| PiperTTS
    PiperTTS --> Speaker
```

---

## Hardware & Node Inventory

All nodes run **Ubuntu Server 26.04.1 LTS** with passwordless SSH and Tailscale mesh networking.

| Hostname | Hardware Specs | Location | Kubernetes Role | Key Workloads |
| :--- | :--- | :--- | :--- | :--- |
| `k3s-master-m700` | Lenovo ThinkCentre M700 (Core i5, 8GB RAM, 250GB SSD) | On-Prem | `control-plane` | k3s API Server, ArgoCD, MinIO (S3), Piper TTS (`/dev/snd`) |
| `k3s-gpu-hp` | HP Pavilion (AMD A12-9800, **GTX 1050 2GB**, 128GB NVMe + 1TB HDD) | On-Prem | `worker` (`gpu=nvidia`) | NVIDIA GPU Operator, Quantized LLM Serving (`Qwen 1.5B` / `Llama 1B`) |
| `k3s-worker-laptop` | Ryzen 7 3700U, 10GB RAM | On-Prem | `worker` (`role=monitoring`) | Prometheus, Alertmanager, Grafana, FastAPI Gateway |
| `cloud-edge-1` | Hetzner Cloud VPS | Cloud (DE) | `worker` (`zone=cloud`) | Public Ingress Routing, Stateless Edge Services |
| *Workstation* | Ryzen 9, 64GB RAM, Radeon RX 570 8GB | On-Prem | *External Admin* | Terraform CLI, `kubectl`, Helm, Local 7B/8B Model Prototyping |

---

## Repository Structure

```text
├── terraform/                 # Infrastructure as Code (Hetzner firewall, k3s bootstrap, Helm releases)
│   ├── modules/               # Reusable Terraform modules
│   └── environments/prod/     # Cluster configuration & provider definitions
├── kubernetes/                # Raw manifests & Helm values managed via GitOps
│   ├── infrastructure/        # NVIDIA GPU Operator, MinIO, Prometheus/Grafana
│   └── workloads/             # LLM Inference, FastAPI Gateway, Piper TTS Service
├── scripts/                   # Node bootstrap, OS hardening, and mount helpers
└── docs/
    ├── architecture/          # Network topology & design decisions
    ├── runbooks/              # Operational guides (adding nodes, swapping models)
    └── post-mortems/          # Root-cause analyses of real cluster incidents
```

---

## Key Engineering Highlights

* **Non-Destructive Hybrid Ingress:** `k3s` is deployed with `--disable=traefik` so the Hetzner VPS continues serving existing web traffic on ports `80/443` while selectively reverse-proxying AI endpoints over Tailscale.
* **Hardware-Aware Scheduling:** Kubernetes `nodeSelector`, taints, and tolerations pin CUDA workloads strictly to `k3s-gpu-hp` and route audio alerts to `k3s-master-m700`.
* **Edge Device Passthrough:** Mounts `/dev/snd` into an unprivileged container running **Piper TTS**, allowing Prometheus Alertmanager webhooks to trigger spoken system diagnostics.
* **Local S3 Model Storage:** Self-hosted **MinIO** stores model artifacts and Terraform remote state without recurring cloud storage fees.

---

## Build Roadmap & Progress

- [x] **Phase 0:** Hardware allocation & hybrid architecture design
- [ ] **Phase 1:** Bare-metal OS provisioning (Ubuntu Server 26.04.1 LTS), SSH hardening, & Tailscale mesh setup
- [ ] **Phase 2:** Multi-node `k3s` cluster bootstrap & Hetzner edge integration
- [ ] **Phase 3:** Terraform automation for MinIO (S3), Helm charts, & GitOps (ArgoCD)
- [ ] **Phase 4:** NVIDIA GPU Operator setup & quantized LLM deployment on GTX 1050
- [ ] **Phase 5:** Prometheus/Grafana GPU telemetry & Piper TTS voice alerting

---

## Getting Started (Admin Workstation)

1. **Clone the repository:**
   ```bash
   git clone https://github.com/ricardovfreixo/homelab.git
   cd homelab
   ```
2. **Configure environment variables:**
   ```bash
   cp terraform/environments/prod/terraform.tfvars.example terraform/environments/prod/terraform.tfvars
   ```
3. **Provision platform services:**
   ```bash
   cd terraform/environments/prod
   terraform init
   terraform plan
   ```

