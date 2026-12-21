# Links dotfiles/ into ~/.config, so edits there apply without a rebuild.
{ config, lib, osConfig, pkgs, ... }:

let
  link = dir: config.lib.file.mkOutOfStoreSymlink "${osConfig.workstation.repoPath}/dotfiles/${dir}";
in
{
  options.workstation = {
    hyprland.enable = lib.mkEnableOption "the Hyprland and Quickshell dotfiles";
  };

  config = lib.mkIf config.workstation.hyprland.enable {
    home.packages = [ pkgs.ghostty pkgs.quickshell ];

    xdg.configFile = {
      hypr.source = link "hypr";
      quickshell.source = link "quickshell";
    };
  };
}
