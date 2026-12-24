# Starship prompt for bash. Its config is a matugen template,
# dotfiles/matugen/templates/starship.toml, so the prompt takes the matugen
# colours; edit the prompt there and run matugen to apply it.
{ config, osConfig, ... }:

{
  programs.starship.enable = true;

  # Written with the other colour files, outside the repo.
  workstation.matugen.templates.starship = {
    input = "${osConfig.workstation.repoPath}/dotfiles/matugen/templates/starship.toml";
    output = "${config.xdg.configHome}/starship.toml";
  };
}
