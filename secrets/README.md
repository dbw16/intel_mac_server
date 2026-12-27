# Secrets

`macbook.yaml` goes here, encrypted with [sops](https://github.com/getsops/sops). It doesn't exist yet.

Fill in the two keys in `.sops.yaml`, then run this from the root of the repo:

```sh
sops secrets/macbook.yaml
```

Put this in the editor that opens, and save:

```yaml
tailscale-auth-key: tskey-auth-...
```

Commit the file. `modules/tailscale.nix` uses it as soon as it exists.
