# Loaded for every Home Manager user on every host.
{
  imports = [ ./hyprland.nix ./matugen.nix ./vscode.nix ];

  programs.bash.enable = true;
}
