{ lib, ... }:
let
  keyFile = ../keys/authorized_keys;
  hasKey = lib.any (line: line != "" && !lib.hasPrefix "#" line) (
    lib.splitString "\n" (builtins.readFile keyFile)
  );
in
{
  warnings = lib.optional (
    !hasKey
  ) "keys/authorized_keys has no SSH keys yet, so nobody can log in to this machine.";

  # Port 22 stays open on the LAN (key only), so there is a way in if
  # Tailscale is down.
  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "prohibit-password";
    };

    # One pre-generated key (scripts/generate-host-key.sh). It identifies the
    # host, decrypts the sops secrets and is the GitHub deploy key.
    hostKeys = [
      {
        type = "ed25519";
        path = "/etc/ssh/ssh_host_ed25519_key";
      }
    ];
  };

  users.users.root.openssh.authorizedKeys.keyFiles = [ keyFile ];
}
