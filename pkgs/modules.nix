{ lib, ... }:

{
  imports = map (name: ./. + "/${name}/module.nix") (import ./names.nix lib);
}
