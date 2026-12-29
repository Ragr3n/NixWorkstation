# Ghostty: turns on home.nix for every user.
{ config, lib, ... }:

{
  # Home Manager side; does nothing until turned on below
  imports = [ { home-manager.sharedModules = [ ./home.nix ]; } ];

  options.workstation = {
    ghostty.enable = lib.mkEnableOption "Ghostty with the theme's font and colour theme";
  };

  config.home-manager.sharedModules = [
    { workstation.ghostty.enable = lib.mkDefault config.workstation.ghostty.enable; }
  ];
}
