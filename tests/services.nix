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
      # Headscale can't issue the certificate that HTTPS needs.
      systemd.services.rex-tailscale-serve.script = lib.mkForce ''
        ${pkgs.tailscale}/bin/tailscale wait
        ${pkgs.tailscale}/bin/tailscale serve --bg --http=7297 unix:/run/user/0/rex/tailscale-serve.sock
      '';

      # Stands in for an upgrade that changes Rex.
      specialisation.new-rex.configuration.systemd.user.services.rex.environment.UPGRADED = "1";

      environment.systemPackages = [ pkgs.netcat ];
      virtualisation.memorySize = 2048;
    };

  nodes.lan =
    { pkgs, rex, ... }:
    {
      services.avahi = {
        enable = true;
        nssmdns4 = true;
      };
      # Joins the tailnet as a person's device, like a phone.
      services.tailscale.enable = true;
      security.pki.certificateFiles = [ "${cert}/cert.pem" ];
      environment.systemPackages = [
        pkgs.netcat
        rex.packages.${pkgs.stdenv.hostPlatform.system}.rex
      ];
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
    from datetime import timedelta

    # Fail quickly instead of the default 15 minutes per wait.
    limit = timedelta(minutes=2)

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
        # A clean exit, like a reload that arrives while avahi is starting.
        server.succeed("systemctl kill avahi-daemon")
        lan.wait_until_succeeds("getent ahostsv4 server.local", timeout=limit)

    with subtest("only SSH is reachable from the LAN"):
        lan.wait_until_succeeds("nc -z -w 5 server 22", timeout=limit)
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

    with subtest("Rex starts at boot and is reachable over SSH"):
        # Nobody has logged in, so only lingering can have started it.
        server.wait_for_unit("rex.service", "root")

        lan.succeed('mkdir -p -m 700 /root/.ssh && ssh-keygen -q -t ed25519 -N "" -f /root/.ssh/id_ed25519')
        lan.succeed("ssh-keyscan server > /root/.ssh/known_hosts")
        key = lan.succeed("cat /root/.ssh/id_ed25519.pub").strip()
        server.succeed(f"mkdir -p -m 700 /root/.ssh && echo '{key}' >> /root/.ssh/authorized_keys")

        rex = "rex --timeout 60s -S ssh://root@server"
        lan.succeed(f"{rex} new work")
        # Anything typed before the prompt is up gets lost.
        lan.wait_until_succeeds(f"{rex} capture -s work | grep ➜", timeout=limit)
        lan.succeed(f"{rex} send -s work 'echo zsh=$ZSH_VERSION theme=$ZSH_THEME; command -v git'")
        lan.succeed(f"{rex} send-key -s work enter")
        lan.wait_until_succeeds(f"{rex} capture -s work | grep ^/run/", timeout=limit)
        screen = lan.succeed(f"{rex} capture -s work --trim --unwrap")
        print(screen)
        assert "theme=robbyrussell" in screen, "not in zsh with Oh My Zsh"
        assert "/run/current-system/sw/bin/git" in screen, "PATH is wrong"
        # The session is in the boot-time server, not one that SSH started.
        server.succeed("systemctl --user -M root@ show -P MainPID rex | grep -x $(pgrep -fx '[^ ]*/bin/rex server run .*')")

    with subtest("Rex is reachable from a personal Tailscale device, without SSH"):
        key = headscale.succeed("headscale preauthkeys -u 1 create").strip()
        lan.succeed(f"tailscale up --login-server=${headscaleUrl} --auth-key={key}")
        server.wait_for_unit("rex-tailscale-serve.service")
        rex = "rex --timeout 60s -S http://server.tailnet:7297"
        lan.wait_until_succeeds(f"{rex} ls | grep work", timeout=limit)
        print(lan.succeed(f"{rex} whoami"))
        # Cmd+Enter splits the pane. The test has no Mac app to press the key.
        server.wait_for_unit("rex-config.service")
        lan.succeed(f"{rex} keymap | grep cmd+enter")
        lan.succeed(f"{rex} do -s work split_color")
        lan.succeed(f"{rex} block ls | grep -c terminal.shell | grep -x 2")
        # Only through Tailscale, not from the rest of the LAN.
        lan.fail("nc -z -w 5 server 7297")

    with subtest("an upgrade that changes Rex restarts it"):
        show_pid = "systemctl --user -M root@ show -P MainPID rex"
        old_pid = server.succeed(show_pid).strip()
        server.succeed("/run/current-system/specialisation/new-rex/bin/switch-to-configuration test")
        server.wait_for_unit("rex.service", "root")
        new_pid = server.succeed(show_pid).strip()
        assert new_pid not in ["0", old_pid], "still running the old Rex"
        server.succeed(f"tr '\\0' '\\n' < /proc/{new_pid}/environ | grep -x UPGRADED=1")
        # Still reachable from the tailnet afterwards.
        lan.wait_until_succeeds(f"{rex} ls", timeout=limit)

    with subtest("closing the lid does nothing and sleep is disabled"):
        server.succeed("busctl get-property org.freedesktop.login1 /org/freedesktop/login1 org.freedesktop.login1.Manager HandleLidSwitch | grep ignore")
        server.fail("systemctl start suspend.target")
  '';
}
