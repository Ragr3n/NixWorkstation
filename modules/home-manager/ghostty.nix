# Ghostty's config: the theme's monospace font (modules/nixos/theme.nix),
# matugen colours, and some padding. The colours are a matugen template,
# dotfiles/matugen/templates/ghostty-colors, that the config loads.
{ config, lib, osConfig, ... }:

let
  font = osConfig.workstation.theme.fonts.monospace;
in
{
  xdg.configFile."ghostty/config".text = ''
    ${lib.optionalString (font != null) "font-family = ${font.name}"}

    window-padding-x = 8
    window-padding-y = 8
    window-padding-balance = true

    # "?": no error before matugen has written it.
    config-file = ?colors
  '';

  # Written with the other colour files, outside the repo.
  workstation.matugen.templates.ghostty = {
    input = "${osConfig.workstation.repoPath}/dotfiles/matugen/templates/ghostty-colors";
    output = "${config.xdg.configHome}/ghostty/colors";
  };
}
