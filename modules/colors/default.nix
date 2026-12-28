# The host's default colour theme, for every user's `theme` command
# (home.nix). A user can pick another with `theme <name>`.
{ lib, ... }:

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
}
