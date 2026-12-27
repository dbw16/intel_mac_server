#!/usr/bin/env bash
# Make the Mac's SSH host key ahead of time, so it can decrypt its secrets on
# first boot. Run from `nix develop`. Safe to re-run: it keeps an existing key.
set -euo pipefail
cd "$(dirname "$0")/.."

# Laid out like the Mac's own filesystem, because install.sh copies it to /.
key=host-key/etc/ssh/ssh_host_ed25519_key

if [[ ! -f $key ]]; then
  # These directory modes end up on the Mac, so don't let a strict umask leak in.
  (umask 022 && mkdir -p "$(dirname "$key")")
  ssh-keygen -q -t ed25519 -N "" -C macbook -f "$key"
  echo "Created $key"
fi

cat <<EOF

1. Put this in .sops.yaml as the macbook key:

   $(ssh-to-age -i "$key.pub")

2. Add this as a read-only deploy key, so the Mac can pull this repo:
   https://github.com/dbw16/intel_mac_server/settings/keys/new

   $(cat "$key.pub")

3. Back up $key in your password manager. It is not in Git.
EOF
