{ pkgs, ... }:
{
  nix = {
    settings.experimental-features = [
      "nix-command"
      "flakes"
    ];

    # Old generations are your rollback path, so keep a month of them.
    gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 30d";
    };
    optimise.automatic = true;
  };

  networking.firewall.enable = true;

  environment.systemPackages = with pkgs; [
    git
    htop
    vim
  ];
}
