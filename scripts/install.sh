#!/usr/bin/env bash
# Install NixOS on a Mac that has booted the installer ISO. WIPES ITS DISK.
# Run from `nix develop`.
#
# Usage: scripts/install.sh [root@host]
set -euo pipefail
cd "$(dirname "$0")/.."

target=${1:-root@macbook-installer.local}

die() {
  echo "error: $*" >&2
  exit 1
}

grep -qE '^(ssh-|ecdsa-|sk-)' keys/authorized_keys ||
  die "keys/authorized_keys is empty, so you would be locked out"
[[ -f host-key/etc/ssh/ssh_host_ed25519_key ]] ||
  die "no host key yet, run scripts/generate-host-key.sh first"
git ls-files --error-unmatch secrets/macbook.yaml >/dev/null 2>&1 ||
  echo "warning: secrets/macbook.yaml is not in Git, so the Mac won't join Tailscale by itself" >&2

disk=$(nix eval --raw .#nixosConfigurations.macbook.config.disko.devices.disk.main.device)

# The installer makes a new host key on every boot, so there is nothing to pin.
remote() {
  ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR "$target" "$@"
}

echo "Disks on $target:"
remote lsblk -d -o NAME,SIZE,MODEL,TRAN
echo
echo "Their permanent names:"
remote "find /dev/disk/by-id -name 'ata-*' -o -name 'nvme-*' | grep -v -- '-part' | sort" || true
echo
remote test -b "$disk" ||
  die "$disk doesn't exist on $target, fix the device in hosts/macbook/disk.nix"
[[ $(remote lsblk -dno TRAN "$disk") != usb ]] ||
  die "$disk is a USB disk, probably the installer itself, fix the device in hosts/macbook/disk.nix"

echo
echo "This erases ALL of $disk on $target, including macOS."
read -rp "Type the disk path to continue: " answer
[[ $answer == "$disk" ]] || die "cancelled, nothing was changed"

# An Apple silicon Mac can't build x86 Linux, so the target does the building.
nixos-anywhere \
  --flake .#macbook \
  --target-host "$target" \
  --build-on remote \
  --extra-files host-key
