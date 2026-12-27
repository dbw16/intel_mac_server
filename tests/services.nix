# Runs the server modules in a VM. Disk layout and hardware are left out, since
# those only make sense on the real machine.
{
  name = "services";

  nodes.server =
    { sops-nix, lib, ... }:
    {
      imports = [
        sops-nix.nixosModules.sops
        ../modules
      ];

      # The VM has neither the real host key nor internet access.
      sops.secrets = lib.mkForce { };
      services.tailscale.authKeyFile = lib.mkForce null;
      system.autoUpgrade.enable = lib.mkForce false;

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
        server.wait_for_unit("adguardhome.service")
        server.wait_for_open_port(22)
        server.wait_for_open_port(53)
        server.wait_for_open_port(3000)

    with subtest("only SSH is reachable from the LAN"):
        lan.wait_until_succeeds("nc -z -w 5 server 22")
        lan.fail("nc -z -w 5 server 53")
        lan.fail("nc -z -w 5 server 3000")

    with subtest("closing the lid does nothing and sleep is disabled"):
        server.succeed("busctl get-property org.freedesktop.login1 /org/freedesktop/login1 org.freedesktop.login1.Manager HandleLidSwitch | grep ignore")
        server.fail("systemctl start suspend.target")
  '';
}
