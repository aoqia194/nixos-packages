lib:
builtins.attrNames (
  lib.filterAttrs (
    name: type: type == "directory" && builtins.pathExists (./. + "/${name}/package.nix")
  ) (builtins.readDir ./.)
)
