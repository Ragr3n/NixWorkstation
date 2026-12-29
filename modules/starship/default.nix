{ config, lib, ... }:

{
  imports = [ { home-manager.sharedModules = [ ./home.nix ]; } ];

  options.workstation = {
    starship.enable = lib.mkEnableOption "the starship prompt for bash";
  };

  config.home-manager.sharedModules = [
    { workstation.starship.enable = lib.mkDefault config.workstation.starship.enable; }
  ];
}
