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
      # This machine may serve DNS to the tailnet, so it must not depend on
      # the tailnet for its own.
      "--accept-dns=false"
    ];
  };

  networking.firewall.trustedInterfaces = [ config.services.tailscale.interfaceName ];
}
