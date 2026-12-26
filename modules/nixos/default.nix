# Imports every other .nix file in this folder, so a new module only needs its
# file (scripts/new-module.py makes one). base.nix always applies. The others
# do nothing until a host sets workstation.<name>.enable = true, or another
# module turns them on (see the mkDefault lines in hyprland.nix and
# minimal-desktop.nix).
let
  files = builtins.attrNames (builtins.readDir ./.);
  modules = builtins.filter (f: f != "default.nix" && builtins.match ".*\\.nix" f != null) files;
in
{
  imports = map (f: ./. + "/${f}") modules;
}
