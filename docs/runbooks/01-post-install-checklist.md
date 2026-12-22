# Runbook 01: Post-Install Ubuntu 26.04.1 LTS & Tailscale Checklist

Run these steps right after installing Ubuntu Server 26.04.1 LTS on the three home machines and preparing the existing Hetzner VPS.

---

## 1. SSH Key Setup (From Main Desktop)

If you didn't import your SSH key during the Ubuntu installer, copy your public key from your **Main Desktop** to each node:

```bash
ssh-copy-id <user>@<node-lan-ip>
```

Once Tailscale is active, disable password authentication in `/etc/ssh/sshd_config` (or `/etc/ssh/sshd_config.d/99-hardening.conf`):

```ini
PasswordAuthentication no
PubkeyAuthentication yes
PermitRootLogin no
```

Then reload SSH:

```bash
sudo systemctl reload ssh
```

---

## 2. Base OS & Tailscale Setup (All 4 Nodes)

Copy `scripts/01-base-node-setup.sh` (or clone this repo) to each node and run with the node's target hostname:

| Node | Command |
| :--- | :--- |
| ThinkCentre M700 | `sudo ./scripts/01-base-node-setup.sh --hostname k3s-master-m700` |
| HP Pavilion | `sudo ./scripts/01-base-node-setup.sh --hostname k3s-gpu-hp` |
| Ryzen 7 Laptop | `sudo ./scripts/01-base-node-setup.sh --hostname k3s-worker-laptop` |
| Hetzner VPS | `sudo ./scripts/01-base-node-setup.sh --hostname cloud-edge-1` |

Join each node to your Tailscale tailnet:

```bash
sudo tailscale up --ssh
```

Verify connectivity from your **Main Desktop**:

```bash
tailscale status
tailscale ping k3s-master-m700
```

---

## 3. Hardware-Specific Configuration

### A. ThinkCentre M700 (`k3s-master-m700`) — ALSA Audio (`/dev/snd`)
Verify physical speakers work before containerizing Piper TTS:

```bash
sudo ./scripts/02-node-specific-setup.sh --audio
speaker-test -t wav -c 2 -l 1
```

If no sound plays, run `alsamixer`, unmute `Master` / `Speaker` (`M` key), and raise volume.

### B. HP Pavilion (`k3s-gpu-hp`) — 1TB HDD at `/mnt/models`
Identify the 1TB HDD device name (do **not** pick the 128GB NVMe OS drive):

```bash
lsblk -o NAME,SIZE,MODEL,FSTYPE,MOUNTPOINT
```

Mount it persistently via UUID (add `--format` only if the disk has no existing filesystem):

```bash
sudo ./scripts/02-node-specific-setup.sh --mount-models /dev/sda --format
```

### C. Ryzen 7 Laptop (`k3s-worker-laptop`) — Disable Lid-Close Sleep
Prevent the laptop from suspending when the lid is closed:

```bash
sudo ./scripts/02-node-specific-setup.sh --laptop
```

---

## 4. Verification Gate

Before moving to Phase 2 (`k3s` bootstrap):
- [ ] All 4 nodes appear `online` in `tailscale status`
- [ ] Passwordless SSH works over Tailscale hostnames
- [ ] `swapon --show` returns empty on all 4 nodes
- [ ] `df -h /mnt/models` shows the 1TB HDD on `k3s-gpu-hp`
- [ ] `speaker-test` produces audio on `k3s-master-m700`
- [ ] Closing the lid on `k3s-worker-laptop` does not drop `tailscale ping`
