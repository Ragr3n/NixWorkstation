# Starship prompt for bash. Its config is a matugen template,
# dotfiles/matugen/templates/starship.toml, so the prompt takes the matugen
# colours; edit the prompt there and run matugen to apply it. Without matugen,
# starship uses its default prompt. Enabled by modules/nixos/terminal.nix.
{ config, lib, ... }:

{
  options.workstation = {
    starship.enable = lib.mkEnableOption "the starship prompt";
  };

  config = lib.mkIf config.workstation.starship.enable {
    programs.starship.enable = true;

    # Written with the other colour files, outside the repo.
    workstation.matugen.templates.starship = {
      input = "${config.workstation.dotfiles}/matugen/templates/starship.toml";
      output = "${config.xdg.configHome}/starship.toml";
    };
  };
}
