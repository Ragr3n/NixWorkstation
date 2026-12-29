# Firefox: turns on home.nix for every user.
{ config, lib, ... }:

{
  # Home Manager side; does nothing until turned on below
  imports = [ { home-manager.sharedModules = [ ./home.nix ]; } ];

  options.workstation = {
    firefox.enable = lib.mkEnableOption "Firefox";
  };

  config = lib.mkIf config.workstation.firefox.enable {
    home-manager.sharedModules = [ { workstation.firefox.enable = lib.mkDefault true; } ];
  };
}
