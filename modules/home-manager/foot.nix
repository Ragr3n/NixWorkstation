# foot, set up like Ghostty (ghostty.nix): the theme's monospace font
# (modules/nixos/theme.nix), matugen colours, padding, and keys for tmux. The
# colours are a matugen template, dotfiles/matugen/templates/foot-colors.ini,
# that the config loads. Enabled by modules/nixos/terminal.nix.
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
          # Instead of no padding; "center" spreads what's left over evenly.
          pad = "8x8 center";
        } // lib.optionalAttrs (font != null) {
          # Instead of size 8; Ghostty's default size.
          font = "${font.name}:size=13";
        } // lib.optionalAttrs config.workstation.matugen.enable {
          # Only with matugen, which writes it: foot won't start if it's missing.
          include = colors;
        };

        # tmux's new and close window (modules/home-manager/tmux.nix). Plainly
        # sent they'd arrive as Ctrl+T and Ctrl+W, so send them as CSI u codes
        # ("t" and "w" with Ctrl+Shift), which tmux tells apart. foot already sends
        # tmux's Ctrl+Enter, Ctrl+Shift+Enter and Ctrl+Escape that way.
        text-bindings = {
          "\\x1b[116;6u" = "Control+Shift+t";
          "\\x1b[119;6u" = "Control+Shift+w";
        };
      };
    };

    # Written with the other colour files, outside the repo.
    workstation.matugen.templates.foot = {
      input = "${config.workstation.dotfiles}/matugen/templates/foot-colors.ini";
      output = colors;
    };
  };
}
