# System side of Firefox: enables modules/home-manager/firefox.nix for the user,
# which installs and configures it.
{ config, lib, ... }:

{
  options.workstation = {
    firefox.enable = lib.mkEnableOption "Firefox";
  };

  config = lib.mkIf config.workstation.firefox.enable {
    home-manager.users.${config.workstation.user}.workstation.firefox.enable = true;
  };
}
