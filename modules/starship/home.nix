# Starship prompt for bash. Its config is a template, starship.toml, so the
# prompt takes the colour theme's colours (modules/colors); edit the prompt
# there and run `theme reload` to apply it. Without colour themes, starship
# uses its default prompt. Enabled by default.nix.
{ config, lib, ... }:

{
  options.workstation = {
    starship.enable = lib.mkEnableOption "the starship prompt";
  };

  config = lib.mkIf config.workstation.starship.enable {
    programs.starship.enable = true;

    # Read at every prompt, so it applies at once.
    workstation.colors.templates.starship = {
      template = ./starship.toml;
      target = "${config.xdg.configHome}/starship.toml";
    };
  };
}
