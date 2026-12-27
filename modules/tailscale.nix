{ config, ... }:
{
  services.tailscale = {
    enable = true;
    openFirewall = true;
    # Joins the tailnet on first boot. scripts/install.sh puts the key there, and
    # the key's tag is applied to this machine.
    authKeyFile = "/etc/tailscale-auth-key";
    extraUpFlags = [ "--advertise-exit-node" ];
    # Turns on the IP forwarding an exit node needs.
    useRoutingFeatures = "server";
  };

  # Keep trying if the internet isn't up yet on first boot.
  systemd.services.tailscaled-autoconnect.serviceConfig = {
    Restart = "on-failure";
    RestartSec = "30s";
  };

  networking.firewall.trustedInterfaces = [ config.services.tailscale.interfaceName ];
}
