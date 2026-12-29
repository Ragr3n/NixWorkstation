# foot, set up like Ghostty: the theme's font and colours, and keys for tmux.
{ config, lib, osConfig, ... }:

let
  theme = osConfig.workstation.theme;
  font = if theme.enable then theme.fonts.monospace else null;
  colors = "${config.xdg.configHome}/foot/colors.ini";
in
{
  options.workstation = {
    foot.enable = lib.mkEnableOption "foot";
  };

  config = lib.mkIf config.workstation.foot.enable {
    programs.foot = {
      enable = true;
      settings = {
        main = {
          # "center" spreads the leftover space evenly
          pad = "8x8 center";
        } // lib.optionalAttrs (font != null) {
          # Ghostty's default size
          font = "${font.name}:size=13";
        } // lib.optionalAttrs config.workstation.colors.enable {
          # foot won't start if it's missing
          include = colors;
        };

        # Sent as CSI u, so tmux can tell Ctrl+Shift+T/W from Ctrl+T/W.
        text-bindings = {
          "\\x1b[116;6u" = "Control+Shift+t";
          "\\x1b[119;6u" = "Control+Shift+w";
        };
      };
    };

    # foot can't reload; new windows get the colours
    workstation.colors.templates.foot = {
      template = ./colors.ini;
      target = colors;
    };
  };
}
