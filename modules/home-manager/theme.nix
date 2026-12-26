# Applies the host's fonts and icon pack (workstation.theme, see
# modules/nixos/theme.nix) to the user's apps. GTK takes them where gtk.enable
# is on, which modules/home-manager/hyprland.nix does. Enabled by
# modules/nixos/theme.nix.
{ config, lib, osConfig, ... }:

let
  cfg = osConfig.workstation.theme;
in
{
  options.workstation = {
    theme.enable = lib.mkEnableOption "the host's fonts and icon pack";
  };

  config = lib.mkIf config.workstation.theme.enable (lib.mkMerge [
    (lib.mkIf (cfg.fonts.sansSerif != null) {
      gtk.font = {
        inherit (cfg.fonts.sansSerif) package name;
        inherit (cfg.fonts) size;
      };
    })
    (lib.mkIf (cfg.icons != null) {
      gtk.iconTheme = { inherit (cfg.icons) package name; };
      # Quickshell looks icons up in this theme; read at login.
      home.sessionVariables.QS_ICON_THEME = cfg.icons.name;
    })
  ]);
}
