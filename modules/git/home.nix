# Git with the user's name and email from workstation.users.<name>.git
{ config, lib, osConfig, ... }:

{
  config = lib.mkIf osConfig.workstation.git.enable {
    programs.git = {
      enable = lib.mkDefault true;
      settings.user = lib.filterAttrs (_: v: v != null)
        (osConfig.workstation.users.${config.home.username}.git or { });
    };
  };
}
