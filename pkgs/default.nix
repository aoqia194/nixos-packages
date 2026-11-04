final: prev:
builtins.listToAttrs (
  map (name: {
    inherit name;
    value = final.callPackage (./. + "/${name}/package.nix") { };
  }) (import ./names.nix prev.lib)
)
