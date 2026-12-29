{ config, lib, ... }:

{
  imports = [ { home-manager.sharedModules = [ ./home.nix ]; } ];

  options.workstation.ghostty = {
    enable = lib.mkEnableOption "Ghostty with the theme's font and colour theme";
  };

  config.home-manager.sharedModules = [
    { workstation.ghostty.enable = lib.mkDefault config.workstation.ghostty.enable; }
  ];
}
