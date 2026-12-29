# Ghostty with the theme's font and colours, and keys passed on to tmux.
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

      # "performable:" passes these on to tmux when Ghostty has nothing to do with them.
      ${lib.concatMapStrings (n: "keybind = performable:alt+${n}=goto_tab:${n}\n")
        [ "1" "2" "3" "4" "5" "6" "7" "8" ]}keybind = performable:alt+9=last_tab
      ${lib.concatMapStrings (d: "keybind = performable:ctrl+alt+arrow_${d}=goto_split:${d}\n")
        [ "up" "down" "left" "right" ]}
      # Sent as CSI u, so tmux can tell Ctrl+Shift+T/W from Ctrl+T/W.
      keybind = ctrl+shift+t=csi:116;6u
      keybind = ctrl+shift+w=csi:119;6u
      # For tmux's splits; plainly they'd arrive as Enter.
      keybind = ctrl+enter=csi:13;5u
      keybind = ctrl+shift+enter=csi:13;6u
      # For tmux's close pane; plainly it'd arrive as Escape.
      keybind = ctrl+escape=csi:27;5u

      # "?": no error before `theme` has written it
      config-file = ?colors
    '';

    # SIGUSR2 reloads the config
    workstation.colors.templates.ghostty = {
      template = ./colors;
      target = "${config.xdg.configHome}/ghostty/colors";
      reload = "${lib.getExe' pkgs.procps "pkill"} -USR2 -x ghostty || true";
    };
  };
}
