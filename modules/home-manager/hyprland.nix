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

    # Sets XCURSOR_THEME for Hyprland, and the GTK cursor for apps like Ghostty.
    home.pointerCursor = {
      package = pkgs.bibata-cursors;
      name = "Bibata-Modern-Classic";
      size = 24;
      gtk.enable = true;
    };
    gtk.enable = true; # writes the GTK settings that carry the cursor
  };
}
