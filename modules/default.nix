# Imports every module folder. base always applies; the others do nothing until a host sets
# workstation.<name>.enable = true or another module turns them on.
let
  entries = builtins.readDir ./.;
  modules = builtins.filter (name: entries.${name} == "directory") (builtins.attrNames entries);
in
{
  imports = map (name: ./. + "/${name}") modules;
}
