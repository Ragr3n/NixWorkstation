# Git for every user, with the name and email each user's commits are made
# under, set per user in hosts/<name>/default.nix:
#   workstation.users.alice.git = { name = "Alice"; email = "alice@example.com"; };
{ config, lib, ... }:

{
  options.workstation = {
    git.enable = lib.mkEnableOption "Git for every user";

    users = lib.mkOption {
      type = lib.types.attrsOf (lib.types.submodule {
        options.git = {
          name = lib.mkOption {
            type = lib.types.nullOr lib.types.str;
            default = null;
            example = "Alice Example";
            description = "Name on the user's commits.";
          };
          email = lib.mkOption {
            type = lib.types.nullOr lib.types.str;
            default = null;
            example = "alice@example.com";
            description = "Email on the user's commits.";
          };
        };
      });
    };
  };

  config = lib.mkIf config.workstation.git.enable {
    # A user can opt out: home-manager.users.<name>.programs.git.enable = false.
    home-manager.sharedModules = [ { programs.git.enable = lib.mkDefault true; } ];
    home-manager.users = lib.mapAttrs (_: user: {
      programs.git.settings.user = lib.filterAttrs (_: v: v != null) user.git;
    }) config.workstation.users;
  };
}
