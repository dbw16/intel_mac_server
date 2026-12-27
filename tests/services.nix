# Runs the server modules in a VM. Disk layout and hardware are left out, since
# those only make sense on the real machine.
{ pkgs, ... }:
let
  # Stands in for Tailscale's own servers, which the VMs can't reach.
  headscaleUrl = "https://headscale";
  cert = pkgs.runCommand "headscale-cert" { nativeBuildInputs = [ pkgs.openssl ]; } ''
    mkdir $out
    openssl req -x509 -newkey rsa:2048 -sha256 -days 36500 -nodes \
      -out $out/cert.pem -keyout $out/key.pem \
      -subj /CN=headscale -addext subjectAltName=DNS:headscale
  '';
in
{
  name = "services";

  nodes.server =
    { lib, pkgs, ... }:
    {
      imports = [ ../modules ];

      # The VM has no internet access.
      system.autoUpgrade.enable = lib.mkForce false;

      services.tailscale.extraUpFlags = [ "--login-server=${headscaleUrl}" ];
      security.pki.certificateFiles = [ "${cert}/cert.pem" ];
      # Held back until the test has made an auth key.
      systemd.services.tailscaled-autoconnect.wantedBy = lib.mkForce [ ];

      environment.systemPackages = [ pkgs.netcat ];
      virtualisation.memorySize = 2048;
    };

  nodes.lan = { pkgs, ... }: {
    services.avahi = {
      enable = true;
      nssmdns4 = true;
    };
    environment.systemPackages = [ pkgs.netcat ];
  };

  nodes.headscale = {
    services.headscale = {
      enable = true;
      port = 8080;
      settings = {
        server_url = headscaleUrl;
        policy.path = pkgs.writeText "policy.json" (
          # The same entries the README adds to the real Tailscale policy.
          builtins.toJSON {
            tagOwners."tag:mac-intel-server" = [ "test@" ];
            autoApprovers.exitNode = [ "tag:mac-intel-server" ];
          }
        );
        derp = {
          urls = [ ];
          server = {
            enabled = true;
            region_id = 999;
            stun_listen_addr = "0.0.0.0:3478";
          };
        };
        dns = {
          base_domain = "tailnet";
          override_local_dns = false;
        };
      };
    };
    services.nginx = {
      enable = true;
      virtualHosts.headscale = {
        onlySSL = true;
        sslCertificate = "${cert}/cert.pem";
        sslCertificateKey = "${cert}/key.pem";
        locations."/" = {
          proxyPass = "http://127.0.0.1:8080";
          proxyWebsockets = true;
        };
      };
    };
    networking.firewall.allowedTCPPorts = [ 443 ];
    networking.firewall.allowedUDPPorts = [ 3478 ];
  };

  testScript = ''
    import json

    start_all()
    server.wait_for_unit("multi-user.target")
    lan.wait_for_unit("multi-user.target")

    with subtest("services are running"):
        server.wait_for_unit("sshd.service")
        server.wait_for_unit("tailscaled.service")
        server.wait_for_open_port(22)

    with subtest("joins the tailnet by itself, as a tagged and approved exit node"):
        headscale.wait_for_unit("headscale.service")
        headscale.wait_for_open_port(443)
        headscale.succeed("headscale users create test")
        key = headscale.succeed("headscale preauthkeys -u 1 create --tags tag:mac-intel-server").strip()
        server.succeed(f"install -m 600 <(echo '{key}') /etc/tailscale-auth-key")
        server.succeed("systemctl start tailscaled-autoconnect.service")

        node = json.loads(headscale.succeed("headscale nodes list -o json"))[0]
        print(node)
        assert "tag:mac-intel-server" in json.dumps(node), "not tagged"
        assert "0.0.0.0/0" in node["approved_routes"], "exit node not approved"

        server.succeed("sysctl -n net.ipv4.conf.all.forwarding | grep -x 1")
        server.succeed("sysctl -n net.ipv6.conf.all.forwarding | grep -x 1")

    with subtest("the LAN can find it by its .local name"):
        lan.wait_until_succeeds("getent ahostsv4 server.local")

    with subtest("only SSH is reachable from the LAN"):
        lan.wait_until_succeeds("nc -z -w 5 server 22")
        server.succeed("systemd-run nc -lk 8080")
        server.wait_for_open_port(8080)
        lan.fail("nc -z -w 5 server 8080")

    with subtest("root gets zsh with Oh My Zsh and no setup questions"):
        server.succeed("getent passwd root | grep -E '/zsh$'")
        # Typed into a real login shell, because zsh only asks when interactive.
        server.succeed("""printf '%s\\n' 'print -r -- theme=$ZSH_THEME prompt=$RPROMPT' 'alias gst' 'whence -w _zsh_autosuggest_start' exit > /tmp/typed""")
        shell = server.succeed("TERM=xterm-ghostty script -qec 'zsh -li' /dev/null < /tmp/typed")
        print(shell)
        for expected in ["theme=robbyrussell", "prompt=%F{red}%m%f", "git status", "_zsh_autosuggest_start: function"]:
            assert expected in shell, f"{expected} missing"
        assert "configuration function" not in shell, "zsh asked setup questions"
        server.succeed("infocmp xterm-ghostty")

    with subtest("closing the lid does nothing and sleep is disabled"):
        server.succeed("busctl get-property org.freedesktop.login1 /org/freedesktop/login1 org.freedesktop.login1.Manager HandleLidSwitch | grep ignore")
        server.fail("systemctl start suspend.target")
  '';
}
