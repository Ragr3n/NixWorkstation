# Links the user's dotfiles (modules/dotfiles) into ~/.config.
{ config, lib, osConfig, pkgs, ... }:

let
  link = dir: config.lib.file.mkOutOfStoreSymlink "${config.workstation.dotfiles}/${dir}";
in
{
  options.workstation = {
    hyprland.enable = lib.mkEnableOption "the Hyprland and Quickshell dotfiles";
  };

  config = lib.mkIf config.workstation.hyprland.enable {
    home.packages = [ pkgs.quickshell pkgs.hyprshot ];

    xdg.configFile = {
      hypr.source = link "hypr";
      quickshell.source = link "quickshell";
    };

    # XCURSOR_THEME for Hyprland, and the GTK cursor
    home.pointerCursor = {
      enable = true;
      package = pkgs.bibata-cursors;
      name = "Bibata-Modern-Classic";
      size = 24;
      gtk.enable = true;
    };
    gtk = {
      enable = true; # writes the GTK settings that carry the cursor
      colorScheme = "dark"; # GTK 3 and 4 settings, and dconf color-scheme for portals
      # adw-gtk3 follows the libadwaita colours that gtk.css sets, so GTK 3 apps get the theme too.
      theme = {
        package = pkgs.adw-gtk3;
        name = "adw-gtk3-dark";
      };
    };

    workstation.colors.templates = {
      # Hyprland won't start without it
      hyprland = {
        template = ./colors.lua;
        target = "${config.workstation.dotfiles}/hypr/colors.lua";
        reload = "[ -z \"\${HYPRLAND_INSTANCE_SIGNATURE:-}\" ] || ${lib.getExe' osConfig.programs.hyprland.package "hyprctl"} reload >/dev/null";
      };
      # Quickshell doesn't notice the file changing, so reload it over IPC (shell.qml).
      quickshell = {
        template = ./Colors.qml;
        target = "${config.workstation.dotfiles}/quickshell/common/Colors.qml";
        reload = "[ -z \"\${HYPRLAND_INSTANCE_SIGNATURE:-}\" ] || ${lib.getExe pkgs.quickshell} ipc call shell reload >/dev/null";
      };
    } // lib.genAttrs [ "gtk3" "gtk4" ] (gtk: {
      # GTK apps take it when opened
      template = ./gtk.css;
      target = "${config.xdg.configHome}/gtk-${lib.removePrefix "gtk" gtk}.0/gtk.css";
    });
  };
}
