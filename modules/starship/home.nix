# Starship prompt for bash, from the template starship.toml so it takes the theme's colours.
{ config, lib, ... }:

{
  options.workstation = {
    starship.enable = lib.mkEnableOption "the starship prompt";
  };

  config = lib.mkIf config.workstation.starship.enable {
    programs.starship.enable = true;

    # Read at every prompt
    workstation.colors.templates.starship = {
      template = ./starship.toml;
      target = "${config.xdg.configHome}/starship.toml";
    };
  };
}
