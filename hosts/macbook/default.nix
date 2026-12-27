{
  imports = [
    ./disk.nix
    ./hardware.nix
    ../../modules
  ];

  networking.hostName = "intel-mac-server";
  time.timeZone = "Europe/Dublin";

  # The NixOS release this machine was first installed with. It controls the
  # format of stateful data, so leave it alone when upgrading nixpkgs.
  system.stateVersion = "26.11";
}
