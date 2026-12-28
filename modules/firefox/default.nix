# System side of Firefox: turns on home.nix for every user, which installs and
# configures it.
{ config, lib, ... }:

{
  # The Home Manager side, loaded for every user. It does nothing until it is
  # turned on, below.
  imports = [ { home-manager.sharedModules = [ ./home.nix ]; } ];

  options.workstation = {
    firefox.enable = lib.mkEnableOption "Firefox";
  };

  config = lib.mkIf config.workstation.firefox.enable {
    home-manager.sharedModules = [ { workstation.firefox.enable = lib.mkDefault true; } ];
  };
}
