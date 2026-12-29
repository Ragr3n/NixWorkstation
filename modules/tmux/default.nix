# tmux: turns on home.nix for every user. Hyprland and minimal-desktop turn it on.
{ config, lib, ... }:

{
  # Home Manager side; does nothing until turned on below
  imports = [ { home-manager.sharedModules = [ ./home.nix ]; } ];

  options.workstation = {
    tmux.enable = lib.mkEnableOption "tmux with Omarchy's keys and the colour theme";
  };

  config.home-manager.sharedModules = [
    { workstation.tmux.enable = lib.mkDefault config.workstation.tmux.enable; }
  ];
}
