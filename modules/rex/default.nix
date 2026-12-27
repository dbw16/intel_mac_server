# Rex server for root, started at boot. Your Tailscale devices reach it at
# https://<hostname>.<tailnet>.ts.net:7297, through the Mac's own Tailscale
# connection, so it needs no key or tailnet device of its own.
{
  config,
  pkgs,
  rex,
  ...
}:
let
  package = rex.packages.${pkgs.stdenv.hostPlatform.system}.rex;
  tailscale = "${config.services.tailscale.package}/bin/tailscale";
  socket = "/run/user/0/rex/tailscale-serve.sock";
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
      # A tagged machine has no owner for Rex to check callers against, so let in
      # everyone Tailscale identifies. They get root, so the Tailscale policy
      # decides who that is.
      ExecStart = "${package}/bin/rex server run --log-format text --extra-listen tailnet-serve://${socket} --tailnet-allow-identified";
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

  # Rex reads shortcuts from the machine a session runs on, so the laptop's own
  # config doesn't apply here. Reloading keeps the sessions open.
  systemd.services.rex-config = {
    description = "Install and reload the Rex config";
    after = [ "user@0.service" ];
    wants = [ "user@0.service" ];
    wantedBy = [ "multi-user.target" ];
    path = [ package ];
    environment = {
      HOME = "/root";
      XDG_RUNTIME_DIR = "/run/user/0";
    };
    script = ''
      mkdir -p /root/.config/rex
      ln -sfT ${./init.lua} /root/.config/rex/init.lua
      # 4 means Rex isn't running, so it reads the config when it starts.
      rex --autostart=false config reload || [ $? = 4 ]
    '';
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
  };

  # Based on the unit in Rex's NixOS module.
  systemd.services.rex-tailscale-serve = {
    description = "Serve Rex to the tailnet";
    after = [
      "tailscaled.service"
      "user@0.service"
    ];
    requires = [ "tailscaled.service" ];
    wants = [ "user@0.service" ];
    wantedBy = [ "multi-user.target" ];
    script = ''
      ${tailscale} wait
      # Not 443, so that stays free for a web server.
      ${tailscale} serve --bg --https=7297 unix:${socket}
    '';
    serviceConfig = {
      # Not oneshot, which would hold up booting until Tailscale connects.
      Type = "exec";
      RemainAfterExit = true;
      ExecStop = "${tailscale} serve --https=7297 off";
      Restart = "on-failure";
      RestartSec = "5s";
    };
  };
}
