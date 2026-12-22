#!/usr/bin/env bash
set -euo pipefail

# Hardware-specific post-install setup for home bare-metal nodes.
# Usage:
#   sudo ./02-node-specific-setup.sh --laptop
#   sudo ./02-node-specific-setup.sh --audio
#   sudo ./02-node-specific-setup.sh --mount-models /dev/sdX [--format]

MODE=""
DISK_DEV=""
DO_FORMAT="false"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --laptop)
      MODE="laptop"
      shift
      ;;
    --audio)
      MODE="audio"
      shift
      ;;
    --mount-models)
      MODE="mount-models"
      DISK_DEV="${2:-}"
      shift 2
      ;;
    --format)
      DO_FORMAT="true"
      shift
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

case "${MODE}" in
  laptop)
    echo "==> Disabling lid-close sleep for k3s-worker-laptop"
    mkdir -p /etc/systemd/logind.conf.d
    cat <<'EOF' >/etc/systemd/logind.conf.d/99-ignore-lid.conf
[Login]
HandleLidSwitch=ignore
HandleLidSwitchExternalPower=ignore
HandleLidSwitchDocked=ignore
EOF
    systemctl restart systemd-logind
    echo "Lid switch sleep disabled."
    ;;

  audio)
    echo "==> Configuring ALSA audio for Piper TTS (/dev/snd) on k3s-master-m700"
    apt-get update -y
    apt-get install -y alsa-utils
    if [[ -n "${SUDO_USER:-}" ]]; then
      usermod -aG audio "${SUDO_USER}"
    fi
    ls -l /dev/snd
    echo "Audio packages installed. Unmute channels with 'alsamixer' if needed,"
    echo "then test speakers with: speaker-test -t wav -c 2 -l 1"
    ;;

  mount-models)
    if [[ -z "${DISK_DEV}" || ! -b "${DISK_DEV}" ]]; then
      echo "Provide a valid block device, e.g. --mount-models /dev/sda" >&2
      lsblk -o NAME,SIZE,TYPE,FSTYPE,MOUNTPOINT
      exit 1
    fi

    EXISTING_FS="$(blkid -o value -s TYPE "${DISK_DEV}" || true)"
    if [[ "${DO_FORMAT}" == "true" ]]; then
      if [[ -n "${EXISTING_FS}" ]]; then
        echo "Refusing to format ${DISK_DEV}: already has filesystem (${EXISTING_FS})." >&2
        echo "Wipe manually with wipefs if you are certain." >&2
        exit 1
      fi
      echo "==> Formatting ${DISK_DEV} as ext4"
      mkfs.ext4 -L models "${DISK_DEV}"
    elif [[ -z "${EXISTING_FS}" ]]; then
      echo "${DISK_DEV} has no filesystem. Re-run with --format to create ext4." >&2
      exit 1
    fi

    UUID="$(blkid -o value -s UUID "${DISK_DEV}")"
    mkdir -p /mnt/models

    if ! grep -q "${UUID}" /etc/fstab; then
      echo "UUID=${UUID} /mnt/models ext4 defaults,nofail,noatime 0 2" >> /etc/fstab
    fi

    mount -a
    df -h /mnt/models
    echo "Mounted ${DISK_DEV} (UUID=${UUID}) at /mnt/models."
    ;;

  *)
    echo "Specify one mode: --laptop | --audio | --mount-models <dev> [--format]" >&2
    exit 1
    ;;
esac
