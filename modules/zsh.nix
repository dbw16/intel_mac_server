# zsh with Oh My Zsh as root's shell.
{ pkgs, ... }:
{
  programs.zsh = {
    enable = true;
    autosuggestions.enable = true;
    ohMyZsh = {
      enable = true;
      theme = "robbyrussell";
      plugins = [ "git" ];
    };

    # Without a ~/.zshrc, zsh asks setup questions at the first login.
    shellInit = "zsh-newuser-install() { :; }";

    # Show which machine this is on the right of the prompt.
    promptInit = "RPROMPT='%F{red}%m%f'";
  };

  users.users.root.shell = pkgs.zsh;

  # So terminal apps work over SSH from Ghostty.
  environment.systemPackages = [ pkgs.ghostty.terminfo ];
}
