# intel_mac_server

A 13-inch 2017 MacBook Pro running as a headless home server. The whole machine is defined here in NixOS: change the repo, merge to `main`, and the Mac applies it within about an hour.

| Path | What it is |
| --- | --- |
| `flake.nix` | Entry point: the server, the installer ISO and tests |
| `hosts/macbook/` | This Mac only: hostname, disk layout, hardware, boot loader |
| `modules/` | What the server does: SSH, Tailscale exit node, `.local` name, lid behaviour, Oh My Zsh, Rex, auto-upgrade |
| `installer/iso.nix` | Installer that accepts your SSH key, so nothing is typed on the Mac |
| `keys/authorized_keys` | Public SSH keys that can log in as root |
| `tests/services.nix` | VM test of the services, run by CI |

## First install

You need [Nix](https://nixos.org/download/) with flakes enabled on your laptop, a USB stick, and a USB-C Ethernet adapter for the Mac.

### 1. Set up your keys

1. Put your public SSH key in `keys/authorized_keys` and merge it to `main`. Then add this to `~/.ssh/config` on your laptop, so SSH and the install script use that key:

   ```
   Host intel-mac-server intel-mac-server.local macbook-installer.local
     User root
     IdentityFile ~/.ssh/home_nix_server
   ```

2. Add these entries to your [Tailscale policy](https://login.tailscale.com/admin/acls/file):

   ```json
   "tagOwners": { "tag:mac-intel-server": ["autogroup:admin"] },
   "autoApprovers": { "exitNode": ["tag:mac-intel-server"] },
   ```

3. Create a [Tailscale auth key](https://login.tailscale.com/admin/settings/keys) with the tag `tag:mac-intel-server`, not reusable and not ephemeral. If you see a pre-approved option, turn it on. Never commit the key: this repo is public.

### 2. Prepare the Mac

Installing erases everything on it, so copy off any files worth keeping.

It needs power, Ethernet and the USB stick at once, but only has two USB-C ports. Use a hub, or charge it fully and install on battery.

### 3. Boot the installer

1. Run the [Installer ISO workflow](https://github.com/dbw16/intel_mac_server/actions/workflows/installer-iso.yml), then download the ISO from [Releases](https://github.com/dbw16/intel_mac_server/releases).
2. Write it to the USB stick with [balenaEtcher](https://etcher.balena.io/) or `dd`.
3. Plug the USB stick and Ethernet into the Mac, hold Option at startup, and pick **EFI Boot**.

After a minute or two, `ssh root@macbook-installer.local` should work from your laptop.

### 4. Install

```sh
scripts/install.sh
```

It lists the Mac's disks, asks before it erases anything, and asks for the Tailscale auth key. If the `.local` name doesn't resolve, pass the address: `scripts/install.sh root@192.168.1.50`.

When the Mac reboots, unplug the USB stick. It joins Tailscale as an exit node by itself, and `ssh root@intel-mac-server` works from any of your Tailscale devices.

## Day to day

**Make a change:** open a pull request, wait for CI, and merge. CI builds the exact system, then tests the install and the services in VMs. Nothing rolls back by itself, so don't merge when CI is red.

**Apply it now:** `systemctl start nixos-upgrade` on the Mac. Logs are in `journalctl -u nixos-upgrade`.

**Undo a change:** revert it on `main`. For an immediate fix, run `nixos-rebuild switch --rollback` on the Mac, but the next hourly run applies `main` again. If it won't boot, pick an older generation in the boot menu.

**Updates:** Dependabot opens a weekly pull request for `flake.lock`, which merges itself when CI passes. That is how security fixes arrive, so look into any that fail. Its monthly pull request for GitHub Actions is yours to merge. The Mac reboots by itself when an update needs it, such as for a new kernel.

**Use the exit node:** pick `intel-mac-server` under Exit Nodes in the Tailscale app on your phone or laptop, and all of that device's internet traffic goes out through the Mac's connection. From a terminal, run `tailscale set --exit-node=intel-mac-server`, and `tailscale set --exit-node=` to stop.

**Use Rex:** the server starts at boot and is at `https://intel-mac-server.<your tailnet>.ts.net:7297` for your Tailscale devices. Add that address as a host in the Rex app on your phone, or on your laptop with `rex hosts add intel-mac-server <address>`. Anyone your Tailscale policy lets reach the Mac gets a root shell this way. An upgrade that changes Rex restarts it, which ends whatever is running in its sessions. Shortcuts are in `modules/rex/init.lua`, a copy of `~/.config/rex/init.lua` on the laptop, because Rex reads them from the machine a session runs on.
