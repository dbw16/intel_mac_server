{ config, lib, ... }:
let
  secretsFile = ../secrets/macbook.yaml;
  # Lets everything build before the encrypted secrets exist. Until then
  # tailscaled runs, but the machine has not joined a tailnet.
  hasSecrets = builtins.pathExists secretsFile;
in
{
  sops.secrets = lib.mkIf hasSecrets {
    tailscale-auth-key.sopsFile = secretsFile;
  };

  services.tailscale = {
    enable = true;
    openFirewall = true;
    authKeyFile = lib.mkIf hasSecrets config.sops.secrets.tailscale-auth-key.path;
    extraUpFlags = [
      "--ssh"
      "--advertise-tags=tag:server"
      # Has to be approved in Tailscale too, see the README.
      "--advertise-exit-node"
    ];
    # Turns on the IP forwarding an exit node needs.
    useRoutingFeatures = "server";
  };

  networking.firewall.trustedInterfaces = [ config.services.tailscale.interfaceName ];
}
