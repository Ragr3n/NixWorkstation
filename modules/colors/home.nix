# Colour themes: `theme <name>` fills in each module's template from themes/<name>.json and
# reloads the apps. The command is theme.py. A module adds a template with
#   workstation.colors.templates.<name> = { template = ./file; target = "..."; reload = "..."; };
# Template syntax:
#   {{primary}}, {{primary.stripped}}  #rrggbb / rrggbb, from "colors", "base16" or "variants"
#   a line with {{name}}               repeated per colour, with {{value}} and {{value.stripped}}
#   {{wallpaper}}                      its path; lines with it are dropped when there's none
{ config, lib, osConfig, pkgs, ... }:

let
  cfg = config.workstation.colors;
  inherit (config.lib.workstation) repoFile;

  manifest = pkgs.writeText "theme-manifest.json" (builtins.toJSON {
    themes = repoFile ./themes;
    wallpapers = "${config.workstation.dotfiles}/quickshell/wallpapers";
    default = cfg.theme;
    templates = lib.mapAttrsToList (name: t: {
      inherit name;
      inherit (t) target reload;
      template = repoFile t.template;
    }) cfg.templates;
  });

  theme = pkgs.writers.writePython3Bin "theme" {
    libraries = [ pkgs.python3Packages.pyyaml ];
    flakeIgnore = [ "E501" ];
  } (builtins.replaceStrings [ "@manifest@" ] [ "${manifest}" ] (builtins.readFile ./theme.py));
in
{
  options.workstation = {
    colors = {
      enable = lib.mkEnableOption "colour themes, applied with the theme command";

      theme = lib.mkOption {
        type = lib.types.str;
        default = osConfig.workstation.colors.theme;
        defaultText = "workstation.colors.theme of the host";
        description = "Theme used until `theme <name>` picks another.";
      };

      templates = lib.mkOption {
        type = lib.types.attrsOf (lib.types.submodule {
          options = {
            template = lib.mkOption {
              type = lib.types.path;
              description = "Template file, in this repo.";
            };
            target = lib.mkOption {
              type = lib.types.str;
              description = "Where the filled-in file goes.";
            };
            reload = lib.mkOption {
              type = lib.types.nullOr lib.types.str;
              default = null;
              description = "Shell command that makes the app reread the file, if it can.";
            };
          };
        });
        default = { };
        description = "Files filled in with the theme's colours, by name.";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [ theme (pkgs.writeShellScriptBin "n-theme" ''exec ${lib.getExe theme} "$@"'') ];

    # theme <Tab>: the themes, reload and import; import <Tab>: files
    programs.bash.initExtra = ''
      _theme() {
        if [ "$COMP_CWORD" -eq 1 ]; then
          mapfile -t COMPREPLY < <(compgen -W "$(${lib.getExe theme} 2>/dev/null | tr -d '*') reload import" -- "''${COMP_WORDS[1]}")
        elif [ "$COMP_CWORD" -eq 2 ] && [ "''${COMP_WORDS[1]}" = import ]; then
          mapfile -t COMPREPLY < <(compgen -f -- "''${COMP_WORDS[2]}")
        fi
      }
      complete -o filenames -F _theme theme n-theme
    '';

    # Apply theme on every rebuild
    home.activation.colors = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
      run ${lib.getExe theme} --activate || echo "theme: couldn't apply the colour theme" >&2
    '';
  };
}
