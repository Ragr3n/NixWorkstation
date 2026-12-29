{ config, lib, ... }:

{
  options.workstation = {
    starship.enable = lib.mkEnableOption "the starship prompt";
  };

  config = lib.mkIf config.workstation.starship.enable {
    programs.starship.enable = true;

    workstation.colors.templates.starship = {
      template = ./starship.toml;
      target = "${config.xdg.configHome}/starship.toml";
    };
  };
}
