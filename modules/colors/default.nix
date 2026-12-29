# The host's default colour theme, for every user's `theme` command
# (home.nix). A user can pick another with `theme <name>`.
{ config, lib, ... }:

let
  inherit (config.workstation) repoOwner repoPath;
  # The colour files the repo owner's theme writes into the checkout's
  # dotfiles/, relative to the repo, e.g. dotfiles/hypr/colors.lua.
  templates = config.home-manager.users.${repoOwner}.workstation.colors.templates or { };
  inRepo = map (lib.removePrefix "${repoPath}/")
    (lib.filter (lib.hasPrefix "${repoPath}/dotfiles/") (map (t: t.target) (lib.attrValues templates)));
  ignored = lib.splitString "\n" (builtins.readFile ../../.gitignore);
  notIgnored = lib.filter (path: !lib.elem path ignored) inRepo;
in
{
  # The Home Manager side, loaded for every user. It does nothing until
  # another module turns it on, as hyprland and minimal-desktop do.
  imports = [ { home-manager.sharedModules = [ ./home.nix ]; } ];

  options.workstation = {
    colors.theme = lib.mkOption {
      type = lib.types.str;
      default = "muted-orange";
      description = "Default colour theme: one of modules/colors/themes/<name>.json.";
    };
  };

  # Generated files mustn't be committed, and a rebuild would overwrite them.
  config.assertions = [
    {
      assertion = notIgnored == [ ];
      message = "these colour theme files are written into dotfiles/ but .gitignore doesn't list them: "
        + lib.concatStringsSep ", " notIgnored;
    }
  ];
}
