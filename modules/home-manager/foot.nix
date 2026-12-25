# foot, set up like Ghostty (ghostty.nix): the theme's monospace font
# (modules/nixos/theme.nix), matugen colours, padding, and keys for tmux. The
# colours are a matugen template, dotfiles/matugen/templates/foot-colors.ini,
# that the config loads.
{ config, lib, osConfig, ... }:

let
  font = osConfig.workstation.theme.fonts.monospace;
  colors = "${config.xdg.configHome}/foot/colors.ini";
in
{
  programs.foot = {
    enable = true;
    settings = {
      main = {
        include = colors;
        # Instead of no padding; "center" spreads what's left over evenly.
        pad = "8x8 center";
      } // lib.optionalAttrs (font != null) {
        # Instead of size 8; Ghostty's default size.
        font = "${font.name}:size=13";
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
    input = "${osConfig.workstation.repoPath}/dotfiles/matugen/templates/foot-colors.ini";
    output = colors;
  };
}
