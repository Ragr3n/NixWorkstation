# foot: turns on home.nix for every user. Hyprland and minimal-desktop turn it on.
{ config, lib, ... }:

{
  # Home Manager side; does nothing until turned on below
  imports = [ { home-manager.sharedModules = [ ./home.nix ]; } ];

  options.workstation = {
    foot.enable = lib.mkEnableOption "foot, set up like Ghostty";
  };

  config.home-manager.sharedModules = [
    { workstation.foot.enable = lib.mkDefault config.workstation.foot.enable; }
  ];
}
