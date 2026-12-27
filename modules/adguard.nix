# DNS on port 53 and the web UI on port 3000. The firewall only lets the tailnet
# reach either. To serve the LAN too, open port 53 (TCP and UDP) here.
{
  services.adguardhome = {
    enable = true;
    host = "0.0.0.0";
    port = 3000;

    # Git is the source of truth: changes made in the web UI are lost on restart.
    mutableSettings = false;

    # No `users` means no login page, so anyone on the tailnet can open the UI.
    settings = {
      dns = {
        bind_hosts = [ "0.0.0.0" ];
        port = 53;
        upstream_dns = [
          "https://dns.quad9.net/dns-query"
          "https://cloudflare-dns.com/dns-query"
        ];
        # Used to look up the names of the upstreams above.
        bootstrap_dns = [
          "9.9.9.9"
          "1.1.1.1"
        ];
      };
      filters = [
        {
          enabled = true;
          id = 1;
          name = "AdGuard DNS filter";
          url = "https://adguardteam.github.io/HostlistsRegistry/assets/filter_1.txt";
        }
      ];
    };
  };
}
