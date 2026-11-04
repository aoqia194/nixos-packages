{
  description = "aoqia's nixos packages";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils = {
      url = "github:numtide/flake-utils";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      flake-utils,
    }:
    let
      lib = nixpkgs.lib;
      pkgNames = import ./pkgs/names.nix lib;
    in
    flake-utils.lib.eachDefaultSystem (
      system:
      let
        pkgs = import nixpkgs {
          inherit system;
          overlays = [ self.overlays.default ];
          config.allowUnfree = true;
        };
      in
      {
        packages = lib.genAttrs pkgNames (name: pkgs.${name});
        checks = self.packages.${system};

        devShells.default = pkgs.mkShell {
          packages = [ pkgs.nixpkgs-fmt ];
        };
      }
    )
    // {
      overlays.default = import ./pkgs;
      nixosModules.default = import ./pkgs/modules.nix;
      homeManagerModules.default = import ./pkgs/hm-modules.nix;
    };
}
