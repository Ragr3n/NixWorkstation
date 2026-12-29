# Git for every user, with their name and email from the host:
#   workstation.users.alice.git = { name = "Alice"; email = "alice@example.com"; };
{ lib, ... }:

{
  imports = [ { home-manager.sharedModules = [ ./home.nix ]; } ];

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
}
