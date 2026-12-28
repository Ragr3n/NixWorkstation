# System side of the starship prompt: turns on home.nix for every user. A user can opt out with
# home-manager.users.<name>.workstation.starship.enable = false.
{ config, lib, ... }:

{
  # The Home Manager side, loaded for every user. It does nothing until it is
  # turned on, below.
  imports = [ { home-manager.sharedModules = [ ./home.nix ]; } ];

  options.workstation = {
    starship.enable = lib.mkEnableOption "the starship prompt for bash";
  };

  config.home-manager.sharedModules = [
    { workstation.starship.enable = lib.mkDefault config.workstation.starship.enable; }
  ];
}
