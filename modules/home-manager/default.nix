# Loaded for every Home Manager user on every host.
{
  imports = [ ./hyprland.nix ./matugen.nix ./vscode.nix ./firefox.nix ./theme.nix ./starship.nix ./ghostty.nix ./tmux.nix ./foot.nix ];

  programs.bash.enable = true;
  
}
