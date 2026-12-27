# Rex server for root, started at boot. Connect to it over SSH with
# `rex -S ssh://root@<hostname>`, so it needs no listener or key of its own.
{ pkgs, rex, ... }:
let
  package = rex.packages.${pkgs.stdenv.hostPlatform.system}.rex;
in
{
  environment.systemPackages = [ package ];

  # Hosts you ssh to from a Rex terminal don't know its terminal type, so this
  # announces a common one instead.
  programs.ssh.extraConfig = "Include ${package}/share/rex/ssh_config.d/50-rex.conf";

  # Start root's user services at boot, not at the first login.
  users.users.root.linger = true;

  # Based on the unit in Rex's home-manager module.
  systemd.user.services.rex = {
    description = "Rex server";
    wantedBy = [ "default.target" ];
    unitConfig.ConditionUser = "root";

    # A restart ends every session, so an upgrade leaves the old version running
    # until you run `systemctl --user restart rex` or reboot.
    restartIfChanged = false;

    # Programs started in Rex need the normal PATH, not the minimal service one.
    enableDefaultPath = false;
    environment = {
      PATH = "/run/wrappers/bin:/root/.nix-profile/bin:/nix/var/nix/profiles/default/bin:/run/current-system/sw/bin";
      TERMINFO_DIRS = "/run/current-system/sw/share/terminfo";
      REX_CGROUP_DELEGATED = "1";
    };

    serviceConfig = {
      Type = "notify";
      ExecStart = "${package}/bin/rex server run --log-format text";
      Restart = "on-failure";
      RestartSec = "5s";
      # Let the server save its sessions before their programs are stopped.
      KillMode = "mixed";
      # Give each terminal its own cgroup, so running out of memory in one
      # doesn't take down the rest.
      OOMPolicy = "continue";
      Delegate = true;
      DelegateSubgroup = "server";
    };
  };
}
