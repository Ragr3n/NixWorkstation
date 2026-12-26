# System side of Firefox: enables modules/home-manager/firefox.nix for every
# user, which installs and configures it.
{ config, lib, ... }:

{
  options.workstation = {
    firefox.enable = lib.mkEnableOption "Firefox";
  };

  config = lib.mkIf config.workstation.firefox.enable {
    home-manager.sharedModules = [ { workstation.firefox.enable = lib.mkDefault true; } ];
  };
}
