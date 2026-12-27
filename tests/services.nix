# Runs the server modules in a VM. Disk layout and hardware are left out, since
# those only make sense on the real machine.
{
  name = "services";

  nodes.server =
    {
      sops-nix,
      lib,
      pkgs,
      ...
    }:
    {
      imports = [
        sops-nix.nixosModules.sops
        ../modules
      ];

      # The VM has neither the real host key nor internet access.
      sops.secrets = lib.mkForce { };
      services.tailscale.authKeyFile = lib.mkForce null;
      system.autoUpgrade.enable = lib.mkForce false;

      environment.systemPackages = [ pkgs.netcat ];
      virtualisation.memorySize = 2048;
    };

  nodes.lan = { pkgs, ... }: {
    environment.systemPackages = [ pkgs.netcat ];
  };

  testScript = ''
    start_all()
    server.wait_for_unit("multi-user.target")
    lan.wait_for_unit("multi-user.target")

    with subtest("services are running"):
        server.wait_for_unit("sshd.service")
        server.wait_for_unit("tailscaled.service")
        server.wait_for_open_port(22)

    with subtest("traffic can be forwarded, as an exit node needs"):
        server.succeed("sysctl -n net.ipv4.conf.all.forwarding | grep -x 1")
        server.succeed("sysctl -n net.ipv6.conf.all.forwarding | grep -x 1")

    with subtest("only SSH is reachable from the LAN"):
        lan.wait_until_succeeds("nc -z -w 5 server 22")
        server.succeed("systemd-run nc -lk 8080")
        server.wait_for_open_port(8080)
        lan.fail("nc -z -w 5 server 8080")

    with subtest("closing the lid does nothing and sleep is disabled"):
        server.succeed("busctl get-property org.freedesktop.login1 /org/freedesktop/login1 org.freedesktop.login1.Manager HandleLidSwitch | grep ignore")
        server.fail("systemctl start suspend.target")
  '';
}
