# base.nix always applies. The others do nothing until a host sets
# workstation.<name>.enable = true.
{
  imports = [
    ./base.nix
    ./secure-boot.nix
    ./hardening.nix
    ./virtualisation.nix
    ./minimal-desktop.nix
    ./hyprland.nix
    ./vscode.nix
    ./firefox.nix
    ./theme.nix
    ./git.nix
  ];
}
