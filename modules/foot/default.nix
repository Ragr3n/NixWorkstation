# System side of foot: turns on home.nix for every user. A user can opt out with
# home-manager.users.<name>.workstation.foot.enable = false.
# Hyprland and minimal-desktop turn it on: their Super+Return runs it.
{ config, lib, ... }:

{
  # The Home Manager side, loaded for every user. It does nothing until it is
  # turned on, below.
  imports = [ { home-manager.sharedModules = [ ./home.nix ]; } ];

  options.workstation = {
    foot.enable = lib.mkEnableOption "foot, set up like Ghostty";
  };

  config.home-manager.sharedModules = [
    { workstation.foot.enable = lib.mkDefault config.workstation.foot.enable; }
  ];
}
