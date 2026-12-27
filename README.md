# intel_mac_server

An Intel MacBook running as a headless home server. The whole machine is defined here in NixOS: change the repo, merge to `main`, and the Mac applies it within about an hour.

| Path | What it is |
| --- | --- |
| `flake.nix` | Entry point: the server, the installer ISO, tests and dev shell |
| `hosts/macbook/` | This Mac only: hostname, disk layout, hardware, boot loader |
| `modules/` | What the server does: SSH, Tailscale exit node, lid behaviour, auto-upgrade |
| `installer/iso.nix` | Installer that accepts your SSH key, so nothing is typed on the Mac |
| `keys/authorized_keys` | Public SSH keys that can log in as root |
| `secrets/`, `.sops.yaml` | Encrypted secrets and who can decrypt them |
| `tests/services.nix` | VM test of the services, run by CI |

## First install

You need [Nix](https://nixos.org/download/) with flakes enabled on your laptop, a USB stick, and a USB-C Ethernet adapter for the Mac. Run the commands from `nix develop`, which provides all the tools.

### 1. Fill in the placeholders

1. Add your public SSH key to `keys/authorized_keys`.
2. Run `age-keygen -o ~/.config/sops/age/keys.txt` (create the folder first). On macOS, sops looks in `~/Library/Application Support/sops/age/keys.txt` instead. Put the public key it prints in `.sops.yaml` as `admin`.
3. Run `scripts/generate-host-key.sh` and follow what it prints. It gives you the `macbook` key for `.sops.yaml` and a read-only deploy key for GitHub. The Mac needs the deploy key because this repo is private.
4. In the [Tailscale policy file](https://login.tailscale.com/admin/acls/file), define the tag, allow SSH to it, and approve it as an exit node. Merge this into what you already have:

   ```json
   {
     "tagOwners": { "tag:server": ["autogroup:admin"] },
     "autoApprovers": { "exitNode": ["tag:server"] },
     "ssh": [
       {
         "action": "accept",
         "src": ["autogroup:admin"],
         "dst": ["tag:server"],
         "users": ["root"]
       }
     ]
   }
   ```

5. Create a [Tailscale auth key](https://login.tailscale.com/admin/settings/keys) that is pre-approved and tagged `tag:server`, then store it as described in [secrets/README.md](secrets/README.md).
6. Commit and merge to `main`.

### 2. Prepare the Mac

**Installing erases macOS.** Copy off anything you want first.

Macs from about 2018 to 2020 have a T2 chip, which blocks other systems by default. Change this *before* wiping macOS: hold Cmd-R at startup, open Utilities > Startup Security Utility, then choose **No Security** and **Allow booting from external or removable media**. See also [T2 Macs](#t2-macs).

### 3. Boot the installer

1. Run the [Installer ISO workflow](https://github.com/dbw16/intel_mac_server/actions/workflows/installer-iso.yml), then download the ISO from [Releases](https://github.com/dbw16/intel_mac_server/releases).
2. Write it to the USB stick with [balenaEtcher](https://etcher.balena.io/) or `dd`.
3. Plug the USB stick and Ethernet into the Mac, hold Option at startup, and pick **EFI Boot**.

After a minute or two, `ssh root@macbook-installer.local` should work from your laptop.

### 4. Install

```sh
scripts/install.sh
```

It lists the Mac's disks and asks before it erases anything. If the disk name is wrong, fix it in `hosts/macbook/disk.nix`. If the `.local` name doesn't resolve, pass the address: `scripts/install.sh root@192.168.1.50`.

When it finishes, the Mac reboots into the server. Remove the USB stick, then try `ssh root@macbook` over Tailscale.

## Day to day

**Make a change:** open a pull request, wait for CI, and merge. CI builds the exact system, then tests the install and the services in VMs. Nothing rolls back by itself, so don't merge when CI is red.

**Apply it now:** `systemctl start nixos-upgrade` on the Mac. Logs are in `journalctl -u nixos-upgrade`.

**Undo a change:** revert it on `main`. For an immediate fix, run `nixos-rebuild switch --rollback` on the Mac, but the next hourly run applies `main` again. If it won't boot, pick an older generation in the boot menu.

**Updates:** Dependabot opens a weekly pull request for `flake.lock`. That is how security fixes arrive, so merge them. New kernels only take effect after you run `reboot`.

**Use the exit node:** pick `macbook` under Exit Nodes in the Tailscale app on your phone or laptop, and all of that device's internet traffic goes out through the Mac's connection. From a terminal, run `tailscale set --exit-node=macbook`, and `tailscale set --exit-node=` to stop.

## T2 Macs

The standard NixOS kernel doesn't support the T2's built-in keyboard and trackpad, so use a USB keyboard if you need the console. If you want them working, add [nixos-hardware](https://github.com/NixOS/nixos-hardware) as a flake input and import its `apple-t2` module in `hosts/macbook/hardware.nix`. That swaps in a patched kernel, which takes a long time to compile unless you also set up a binary cache for it.
