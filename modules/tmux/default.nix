{ config, lib, ... }:

{
  imports = [ { home-manager.sharedModules = [ ./home.nix ]; } ];

  options.workstation = {
    tmux.enable = lib.mkEnableOption "tmux with Omarchy's keys and the colour theme";
  };

  config.home-manager.sharedModules = [
    { workstation.tmux.enable = lib.mkDefault config.workstation.tmux.enable; }
  ];
}
