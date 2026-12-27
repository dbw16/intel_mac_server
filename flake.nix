{
  description = "2017 Intel MacBook home server, defined end to end in NixOS";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      disko,
      sops-nix,
    }:
    let
      inherit (nixpkgs) lib;

      # The Mac itself.
      serverSystem = "x86_64-linux";
      serverPkgs = nixpkgs.legacyPackages.${serverSystem};

      # Machines you might work on this repo from.
      forEachDevSystem =
        f:
        lib.genAttrs [
          "x86_64-linux"
          "aarch64-linux"
          "aarch64-darwin"
        ] (system: f nixpkgs.legacyPackages.${system});
    in
    {
      nixosConfigurations = {
        macbook = lib.nixosSystem {
          modules = [
            disko.nixosModules.disko
            sops-nix.nixosModules.sops
            ./hosts/macbook
          ];
        };

        installer = lib.nixosSystem {
          modules = [ ./installer/iso.nix ];
        };
      };

      packages.${serverSystem}.installer-iso =
        self.nixosConfigurations.installer.config.system.build.isoImage;

      checks.${serverSystem} = {
        # Builds the exact system the Mac would switch to.
        macbook = self.nixosConfigurations.macbook.config.system.build.toplevel;

        # Partitions a virtual disk with disk.nix, installs to it and boots it.
        install = self.nixosConfigurations.macbook.config.system.build.installTest;

        # Boots the server modules in a VM and checks the services come up.
        services = serverPkgs.testers.runNixOSTest {
          imports = [ ./tests/services.nix ];
          node.specialArgs = { inherit sops-nix; };
        };
      };

      devShells = forEachDevSystem (pkgs: {
        default = pkgs.mkShellNoCC {
          packages = with pkgs; [
            age
            nixos-anywhere
            openssh
            sops
            ssh-to-age
          ];
        };
      });

      formatter = forEachDevSystem (pkgs: pkgs.nixfmt-tree);
    };
}
