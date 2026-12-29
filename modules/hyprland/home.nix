# Links this user's dotfiles (workstation.dotfiles, see modules/dotfiles) into
# ~/.config. For the repo owner they're the checkout, so edits apply without a
# rebuild.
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

    # Sets XCURSOR_THEME for Hyprland, and the GTK cursor for apps like Ghostty.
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
      # GTK 3's own Adwaita draws with fixed colours; adw-gtk3 reads the
      # libadwaita colour names the themed gtk.css below sets, so GTK 3 apps
      # (and Electron dialogs, such as VS Code's) take the theme's colours too.
      theme = {
        package = pkgs.adw-gtk3;
        name = "adw-gtk3-dark";
      };
    };

    workstation.colors.templates = {
      # Hyprland's colours, which hyprland.lua loads; it won't start without them.
      hyprland = {
        template = ./colors.lua;
        target = "${config.workstation.dotfiles}/hypr/colors.lua";
        reload = "[ -z \"\${HYPRLAND_INSTANCE_SIGNATURE:-}\" ] || ${lib.getExe' osConfig.programs.hyprland.package "hyprctl"} reload >/dev/null";
      };
      # Quickshell's colours and wallpaper. It doesn't notice the file
      # changing, so shell.qml has an IPC call that reloads it.
      quickshell = {
        template = ./Colors.qml;
        target = "${config.workstation.dotfiles}/quickshell/common/Colors.qml";
        reload = "[ -z \"\${HYPRLAND_INSTANCE_SIGNATURE:-}\" ] || ${lib.getExe pkgs.quickshell} ipc call shell reload >/dev/null";
      };
    } // lib.genAttrs [ "gtk3" "gtk4" ] (gtk: {
      # Recolours Adwaita and libadwaita through each GTK version's user
      # gtk.css. Apps opened afterwards take it.
      template = ./gtk.css;
      target = "${config.xdg.configHome}/gtk-${lib.removePrefix "gtk" gtk}.0/gtk.css";
    });
  };
}
