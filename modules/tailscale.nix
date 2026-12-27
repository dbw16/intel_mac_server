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

  # NixOS only applies a new hostname on reboot, and tailscaled only reads it when
  # it starts. Do both on a switch, so a rename reaches Tailscale by itself.
  system.activationScripts.hostname = "echo ${config.networking.hostName} > /proc/sys/kernel/hostname";
  systemd.services.tailscaled.restartTriggers = [ config.networking.hostName ];

  networking.firewall.trustedInterfaces = [ config.services.tailscale.interfaceName ];
}
