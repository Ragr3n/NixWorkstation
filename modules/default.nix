# Imports every module: each folder here is one, modules/<name>/default.nix,
# with its Home Manager side in modules/<name>/home.nix, which default.nix
# loads for every user. A new module only needs its folder
# (scripts/new-module.py makes one). base always applies. The others do
# nothing until a host sets workstation.<name>.enable = true, or another module
# turns them on (see the mkDefault lines in hyprland and minimal-desktop).
let
  entries = builtins.readDir ./.;
  modules = builtins.filter (name: entries.${name} == "directory") (builtins.attrNames entries);
in
{
  imports = map (name: ./. + "/${name}") modules;
}
