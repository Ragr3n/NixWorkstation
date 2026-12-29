# GTK icons and font, and sway's colours from the theme
{ config, lib, osConfig, ... }:

let
  swaymsg = lib.getExe' osConfig.programs.sway.package "swaymsg";
in
{
  config = lib.mkIf osConfig.workstation.minimal-desktop.enable {
    # GTK settings carry the icon pack and font; without them GTK apps draw empty icons.
    gtk.enable = lib.mkDefault true;

    workstation.colors = {
      enable = lib.mkDefault true;
      templates.sway = {
        template = ./sway-theme;
        target = "${config.xdg.configHome}/sway/theme";
        reload = "[ -z \"\${SWAYSOCK:-}\" ] || ${swaymsg} reload";
      };
    };
  };
}
