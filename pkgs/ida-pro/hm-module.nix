{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.ida-pro;
in
{
  options.programs.ida-pro = {
    enable = lib.mkEnableOption "ida-pro";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.ida-pro.override { patches = cfg.patches; };
      description = "The ida-pro package to use.";
    };

    patches = lib.mkOption {
      type = lib.types.listOf (
        lib.types.submodule {
          options = {
            paths = lib.mkOption { type = lib.types.listOf (lib.types.str); };
            from = lib.mkOption { type = lib.types.str; };
            to = lib.mkOption { type = lib.types.str; };
          };
        }
      );
      default = [ ];
      description = "Byte patches applied to binaries in the postFixup stage.";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [ cfg.package ];
  };
}
