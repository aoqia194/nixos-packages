{ lib, ... }:

let
  names = import ./names.nix lib;
  hasHmModule = name: builtins.pathExists (./. + "/${name}/hm-module.nix");
in
{
  imports = map (name: ./. + "/${name}/hm-module.nix") (builtins.filter hasHmModule names);
}
