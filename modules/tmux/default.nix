# System side of tmux: turns on home.nix for every user. A user can opt out with
# home-manager.users.<name>.workstation.tmux.enable = false.
# Hyprland and minimal-desktop turn it on: their Super+Return runs it.
{ config, lib, ... }:

{
  # The Home Manager side, loaded for every user. It does nothing until it is
  # turned on, below.
  imports = [ { home-manager.sharedModules = [ ./home.nix ]; } ];

  options.workstation = {
    tmux.enable = lib.mkEnableOption "tmux with Omarchy's keys and the colour theme";
  };

  config.home-manager.sharedModules = [
    { workstation.tmux.enable = lib.mkDefault config.workstation.tmux.enable; }
  ];
}
