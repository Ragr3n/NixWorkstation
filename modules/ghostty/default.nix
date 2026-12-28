# System side of Ghostty: turns on home.nix for every user. A user can opt out with
# home-manager.users.<name>.workstation.ghostty.enable = false.
{ config, lib, ... }:

{
  # The Home Manager side, loaded for every user. It does nothing until it is
  # turned on, below.
  imports = [ { home-manager.sharedModules = [ ./home.nix ]; } ];

  options.workstation = {
    ghostty.enable = lib.mkEnableOption "Ghostty with the theme's font and matugen colours";
  };

  config.home-manager.sharedModules = [
    { workstation.ghostty.enable = lib.mkDefault config.workstation.ghostty.enable; }
  ];
}
