# Ghostty: the theme's monospace font (modules/nixos/theme.nix), matugen
# colours, some padding, and keys for tmux. The colours are a matugen template,
# dotfiles/matugen/templates/ghostty-colors, that the config loads. Enabled by
# modules/nixos/terminal.nix.
{ config, lib, osConfig, pkgs, ... }:

let
  theme = osConfig.workstation.theme;
  font = if theme.enable then theme.fonts.monospace else null;
in
{
  options.workstation = {
    ghostty.enable = lib.mkEnableOption "Ghostty";
  };

  config = lib.mkIf config.workstation.ghostty.enable {
    home.packages = [ pkgs.ghostty ];

    xdg.configFile."ghostty/config".text = ''
      ${lib.optionalString (font != null) "font-family = ${font.name}"}

      window-padding-x = 8
      window-padding-y = 8
      window-padding-balance = true

      # Ghostty takes these for its own tabs and splits. "performable:" makes it
      # pass them on, to tmux (modules/home-manager/tmux.nix), when it has none.
      ${lib.concatMapStrings (n: "keybind = performable:alt+${n}=goto_tab:${n}\n")
        [ "1" "2" "3" "4" "5" "6" "7" "8" ]}keybind = performable:alt+9=last_tab
      ${lib.concatMapStrings (d: "keybind = performable:ctrl+alt+arrow_${d}=goto_split:${d}\n")
        [ "up" "down" "left" "right" ]}
      # Ghostty's new and close tab, given to tmux's windows instead. Plainly sent
      # they'd arrive as Ctrl+T and Ctrl+W, so send them as CSI u codes ("t" and
      # "w" with Ctrl+Shift), which tmux tells apart.
      keybind = ctrl+shift+t=csi:116;6u
      keybind = ctrl+shift+w=csi:119;6u
      # Fullscreen and split zoom, given to tmux's pane splits instead; plainly
      # they'd arrive as Enter. Hyprland can still make a window fullscreen.
      keybind = ctrl+enter=csi:13;5u
      keybind = ctrl+shift+enter=csi:13;6u
      # For tmux's close pane; plainly it'd arrive as Escape.
      keybind = ctrl+escape=csi:27;5u

      # "?": no error before matugen has written it.
      config-file = ?colors
    '';

    # Written with the other colour files, outside the repo.
    workstation.matugen.templates.ghostty = {
      input = "${config.workstation.dotfiles}/matugen/templates/ghostty-colors";
      output = "${config.xdg.configHome}/ghostty/colors";
    };
  };
}
