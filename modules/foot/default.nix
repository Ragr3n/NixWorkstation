{ config, lib, ... }:

{
  imports = [ { home-manager.sharedModules = [ ./home.nix ]; } ];

  options.workstation.foot = {
    enable = lib.mkEnableOption "foot, set up like Ghostty";
  };

  config.home-manager.sharedModules = [
    { workstation.foot.enable = lib.mkDefault config.workstation.foot.enable; }
  ];
}
