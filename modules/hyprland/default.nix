# System side of Hyprland. Log in on the TTY and run `start-hyprland`.
# The user side is home.nix, turned on from here.
{ config, lib, ... }:

{
  # The Home Manager side, loaded for every user. It does nothing until it is
  # turned on, below.
  imports = [ { home-manager.sharedModules = [ ./home.nix ]; } ];

  options.workstation = {
    hyprland.enable = lib.mkEnableOption "Hyprland and Quickshell";
  };

  config = lib.mkIf config.workstation.hyprland.enable {
    programs.hyprland.enable = true;
    hardware.graphics.enable = true;

    # Secret storage for apps such as VS Code, unlocked by the TTY login.
    services.gnome.gnome-keyring.enable = true;

    security.rtkit.enable = true;
    services.pipewire = {
      enable = true;
      alsa.enable = true;
      pulse.enable = true;
    };

    # Super+Return runs `foot tmux-session` (dotfiles/hypr/hyprland.lua).
    workstation = {
      foot.enable = lib.mkDefault true;
      tmux.enable = lib.mkDefault true;
    };

    home-manager.sharedModules = [ {
      workstation = {
        hyprland.enable = lib.mkDefault true;
        matugen.enable = lib.mkDefault true;
      };
    } ];
  };
}
