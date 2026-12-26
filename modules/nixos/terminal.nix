# System side of the terminal programs: enables their modules in
# modules/home-manager/ (foot.nix, ghostty.nix, tmux.nix, starship.nix) for
# every user. Hyprland and minimal-desktop turn on foot and tmux, which their
# Super+Return runs.
{ config, lib, ... }:

let
  programs = [ "foot" "ghostty" "tmux" "starship" ];
  cfg = config.workstation;
in
{
  options.workstation = {
    foot.enable = lib.mkEnableOption "foot, set up like Ghostty";
    ghostty.enable = lib.mkEnableOption "Ghostty with the theme's font and matugen colours";
    tmux.enable = lib.mkEnableOption "tmux with Omarchy's keys and a matugen theme";
    starship.enable = lib.mkEnableOption "the starship prompt for bash";
  };

  # A user can opt out of one: home-manager.users.<name>.workstation.tmux.enable = false.
  config.home-manager.sharedModules = map (name: {
    workstation.${name}.enable = lib.mkDefault cfg.${name}.enable;
  }) programs;
}
