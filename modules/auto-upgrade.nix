# Pull main every hour and switch to it.
{
  system.autoUpgrade = {
    enable = true;
    flake = "github:dbw16/intel_mac_server/main#macbook";
    # Versions come from flake.lock, not from channels.
    upgrade = false;
    dates = "hourly";
    randomizedDelaySec = "5min";

    # Reboot when the update has a new kernel, kernel modules or initrd, because
    # those only take effect on boot. Anything else is applied without one.
    allowReboot = true;
  };
}
