# Fonts and icon pack for the whole desktop, changed per host in
# hosts/<name>/default.nix. Fonts go into fontconfig's defaults, which Firefox,
# Quickshell and most apps follow; home.nix applies them and the icons to GTK
# and Quickshell, and the vscode, ghostty and foot modules to VS Code, Ghostty
# and foot. Off, apps keep their own fonts and icons.
# Each defaults to what this repo uses; set one to null to leave the apps'
# own default.
{ config, lib, pkgs, ... }:

let
  cfg = config.workstation.theme;

  # A package and the name apps know what it provides by.
  named = what: example: lib.types.submodule {
    options = {
      package = lib.mkOption {
        type = lib.types.package;
        description = "Package that provides the ${what}.";
      };
      name = lib.mkOption {
        type = lib.types.str;
        example = example;
        description = "Name of the ${what}, as apps list it.";
      };
    };
  };
in
{
  # The Home Manager side, loaded for every user. It does nothing until it is
  # turned on, below.
  imports = [ { home-manager.sharedModules = [ ./home.nix ]; } ];

  options.workstation = {
    theme = {
      enable = lib.mkEnableOption "the fonts and icon pack";

      fonts = {
        sansSerif = lib.mkOption {
          type = lib.types.nullOr (named "font" "Noto Sans");
          default = {
            package = pkgs.inter;
            name = "Inter";
          };
          defaultText = lib.literalExpression ''{ package = pkgs.inter; name = "Inter"; }'';
          description = "Font for interface and page text.";
        };
        monospace = lib.mkOption {
          type = lib.types.nullOr (named "font" "FiraCode Nerd Font Mono");
          default = {
            package = pkgs.nerd-fonts.jetbrains-mono;
            name = "JetBrainsMono Nerd Font Mono";
          };
          defaultText = lib.literalExpression ''{ package = pkgs.nerd-fonts.jetbrains-mono; name = "JetBrainsMono Nerd Font Mono"; }'';
          description = "Font for terminals and code. Quickshell draws its glyphs with it, so pick a Nerd Font.";
        };
        size = lib.mkOption {
          type = lib.types.ints.positive;
          default = 11;
          description = "Point size of interface text in GTK apps.";
        };
      };

      icons = lib.mkOption {
        type = lib.types.nullOr (named "icon theme" "Papirus-Dark");
        default = {
          package = pkgs.tela-icon-theme;
          name = "Tela-dark";
        };
        defaultText = lib.literalExpression ''{ package = pkgs.tela-icon-theme; name = "Tela-dark"; }'';
        description = "Icon pack for GTK apps and Quickshell's launcher.";
      };
    };
  };

  config = lib.mkIf cfg.enable (lib.mkMerge [
    # A user can opt out: home-manager.users.<name>.workstation.theme.enable = false.
    { home-manager.sharedModules = [ { workstation.theme.enable = lib.mkDefault true; } ]; }
    (lib.mkIf (cfg.fonts.sansSerif != null) {
      fonts.packages = [ cfg.fonts.sansSerif.package ];
      fonts.fontconfig.defaultFonts.sansSerif = [ cfg.fonts.sansSerif.name ];
    })
    (lib.mkIf (cfg.fonts.monospace != null) {
      fonts.packages = [ cfg.fonts.monospace.package ];
      fonts.fontconfig.defaultFonts.monospace = [ cfg.fonts.monospace.name ];
    })
  ]);
}
