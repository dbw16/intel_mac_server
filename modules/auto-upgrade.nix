# Pull main every hour and switch to it.
{
  system.autoUpgrade = {
    enable = true;
    # The repo is private, so fetch over SSH with a deploy key rather than github:.
    flake = "git+ssh://git@github.com/dbw16/intel_mac_server?ref=main#macbook";
    # Versions come from flake.lock, not from channels.
    upgrade = false;
    dates = "hourly";
    randomizedDelaySec = "5min";

    # A new kernel is installed but only used after you reboot. Left manual so a
    # bad one can't take the machine down while nobody is near it.
    allowReboot = false;
  };

  programs.ssh = {
    # The host key doubles as a read-only deploy key on the repo.
    extraConfig = ''
      Host github.com
        IdentityFile /etc/ssh/ssh_host_ed25519_key
        IdentitiesOnly yes
    '';

    # https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/githubs-ssh-key-fingerprints
    knownHosts."github.com".publicKey =
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl";
  };
}
