# Git for the main user, with the name and email commits are made under. Each
# host sets them in hosts/<name>/default.nix; nothing is configured until both
# are set.
{ config, lib, ... }:

let
  cfg = config.workstation.git;
in
{
  options.workstation = {
    git = {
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
  };

  config = lib.mkIf (cfg.name != null && cfg.email != null) {
    home-manager.users.${config.workstation.user}.programs.git = {
      enable = true;
      settings.user = { inherit (cfg) name email; };
    };
  };
}
