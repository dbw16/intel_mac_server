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
}
