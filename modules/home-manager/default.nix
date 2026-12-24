# Loaded for every Home Manager user on every host.
{
  imports = [ ./hyprland.nix ./matugen.nix ./vscode.nix ./firefox.nix ./theme.nix ];

  programs.bash.enable = true;
  
}
