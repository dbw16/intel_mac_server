# Makes the machine reachable as <hostname>.local on the LAN.
{
  services.avahi = {
    enable = true;
    openFirewall = true;
    settings.publish = {
      disable-publishing = false;
      publish-addresses = true;
    };
  };

  # A network change tells avahi to reload. If that lands while it is still
  # starting, avahi exits instead, and systemd counts it as a normal stop.
  systemd.services.avahi-daemon.serviceConfig.Restart = "always";
}
