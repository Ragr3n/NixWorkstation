# Colour themes for the user's apps: `theme <name>` fills in every module's
# template with a theme's colours and wallpaper, then reloads the apps that
# can. Themes are themes/<name>.json; the default comes from the host
# (workstation.colors.theme), and `theme <name>` keeps its choice across
# rebuilds. Hyprland and minimal-desktop turn this on. `theme import
# <scheme.yaml>` turns a base16 scheme into a theme. The command is theme.py.
#
# A module adds a template with
#   workstation.colors.templates.<name> = {
#     template = ./colors.ini;          # in the module's folder
#     target = "${config.xdg.configHome}/foot/colors.ini";
#     reload = "...";                   # optional: makes the app reread it
#   };
# Template syntax:
#   {{primary}}             #rrggbb, from the theme's "colors", "base16" or "variants"
#   {{primary.stripped}}    rrggbb
#   a line with {{name}}    repeated for each of "colors", alphabetically, with
#                           {{value}} and {{value.stripped}}
#   {{wallpaper}}           the wallpaper's path; lines with it are left out
#                           when the theme has none or its file is missing
#
# For the repo owner, templates and themes are read from the checkout, so
# `theme reload` applies an edit without a rebuild; other users get the copy
# from their last rebuild.
{ config, lib, osConfig, pkgs, ... }:

let
  cfg = config.workstation.colors;
  # A file in this repo: in the checkout for the owner, else in the Nix store.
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
    flakeIgnore = [ "E501" ]; # long lines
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
    # n-theme too, to sit with the repo's other n- commands.
    home.packages = [ theme (pkgs.writeShellScriptBin "n-theme" ''exec ${lib.getExe theme} "$@"'') ];

    # Every rebuild fills the templates in again with the current theme, so
    # new and changed templates apply and every target exists: Hyprland and
    # foot won't start without theirs. Apps aren't reloaded; run
    # `theme reload` for that.
    home.activation.colors = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
      run ${lib.getExe theme} --activate || echo "theme: couldn't apply the colour theme" >&2
    '';
  };
}
