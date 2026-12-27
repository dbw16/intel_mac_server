# Make a laptop behave like a server: stay awake with the lid shut.
{
  services.logind.settings.Login = {
    HandleLidSwitch = "ignore";
    HandleLidSwitchDocked = "ignore";
    HandleLidSwitchExternalPower = "ignore";
  };

  systemd.targets = {
    sleep.enable = false;
    suspend.enable = false;
    hibernate.enable = false;
    hybrid-sleep.enable = false;
  };

  # Blank the built-in display after a minute.
  boot.kernelParams = [ "consoleblank=60" ];
}
