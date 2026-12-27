{ config, ... }:
{
  # You log in by hand once after installing, see the README.
  services.tailscale = {
    enable = true;
    openFirewall = true;
    # Turns on the IP forwarding an exit node needs.
    useRoutingFeatures = "server";
    extraSetFlags = [ "--advertise-exit-node" ];
  };

  networking.firewall.trustedInterfaces = [ config.services.tailscale.interfaceName ];
}
