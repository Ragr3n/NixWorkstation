# Loads home.nix, which sets workstation.dotfiles for every user: where their
# dotfiles are, in the repo or in a copy.
{
  home-manager.sharedModules = [ ./home.nix ];
}
