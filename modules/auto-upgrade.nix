# Pull main every hour and switch to it.
{
  system.autoUpgrade = {
    enable = true;
    flake = "github:dbw16/intel_mac_server/main#macbook";
    # Versions come from flake.lock, not from channels.
    upgrade = false;
    dates = "hourly";
    randomizedDelaySec = "5min";

    # A new kernel is installed but only used after you reboot. Left manual so a
    # bad one can't take the machine down while nobody is near it.
    allowReboot = false;
  };
}
