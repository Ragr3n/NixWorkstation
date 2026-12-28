# Loads home.nix for every user. It does nothing until another module turns it
# on, as hyprland and minimal-desktop do.
{
  home-manager.sharedModules = [ ./home.nix ];
}
