# Loaded for every Home Manager user on every host. Imports every other .nix
# file in this folder, so a new module only needs its file
# (scripts/new-module.py makes one). The modules do nothing until their NixOS
# side in modules/nixos turns them on; bash always applies.
let
  files = builtins.attrNames (builtins.readDir ./.);
  modules = builtins.filter (f: f != "default.nix" && builtins.match ".*\\.nix" f != null) files;
in
{
  imports = map (f: ./. + "/${f}") modules;

  programs.bash.enable = true;
}
