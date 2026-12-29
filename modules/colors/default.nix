# The host's default colour theme; users switch with `theme <name>`.
{ config, lib, ... }:

let
  inherit (config.workstation) repoOwner repoPath;
  # Files the owner's `theme` writes into dotfiles/, relative to the repo
  templates = config.home-manager.users.${repoOwner}.workstation.colors.templates or { };
  inRepo = map (lib.removePrefix "${repoPath}/")
    (lib.filter (lib.hasPrefix "${repoPath}/dotfiles/") (map (t: t.target) (lib.attrValues templates)));
  ignored = lib.splitString "\n" (builtins.readFile ../../.gitignore);
  notIgnored = lib.filter (path: !lib.elem path ignored) inRepo;
in
{
  # Home Manager side; hyprland and minimal-desktop turn it on
  imports = [ { home-manager.sharedModules = [ ./home.nix ]; } ];

  options.workstation = {
    colors.theme = lib.mkOption {
      type = lib.types.str;
      default = "muted-orange";
      description = "Default colour theme: one of modules/colors/themes/<name>.json.";
    };
  };

  # Generated files mustn't be committed
  config.assertions = [
    {
      assertion = notIgnored == [ ];
      message = "these colour theme files are written into dotfiles/ but .gitignore doesn't list them: "
        + lib.concatStringsSep ", " notIgnored;
    }
  ];
}
