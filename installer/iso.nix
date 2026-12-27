# NixOS installer that needs no typing on the Mac: it boots, gets an address over
# Ethernet and accepts your SSH key as root@macbook-installer.local.
{ lib, modulesPath, ... }:
{
  imports = [
    (modulesPath + "/installer/cd-dvd/installation-cd-minimal.nix")
    ../modules/mdns.nix
  ];

  nixpkgs.hostPlatform = "x86_64-linux";
  networking.hostName = "macbook-installer";
  system.stateVersion = "26.11";

  users.users.root.openssh.authorizedKeys.keyFiles = [ ../keys/authorized_keys ];
  services.openssh.settings.PasswordAuthentication = lib.mkForce false;

  hardware.enableRedistributableFirmware = true;
}
