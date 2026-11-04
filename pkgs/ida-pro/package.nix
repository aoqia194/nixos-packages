{
  pkgs,
  lib,
  stdenv,
  patches ? [ ],
}:

let
  hexToBbe =
    hex:
    lib.concatStrings (
      map (i: "\\x${lib.substring (i * 2) 2 hex}") (lib.range 0 (lib.stringLength hex / 2 - 1))
    );

  hexraysCert = builtins.fetchurl {
    url = "https://abda.nl/lumen/hexrays.crt";
    sha256 = "sha256-SL+upk1NmIwneruZhbGJ1m7ksL3AqgywzTwdlutUBsA=";
  };
in
stdenv.mkDerivation (finalAttrs: {
  pname = "ida-pro";
  version = "9.4.260714";

  dontUnpack = true;
  dontConfigure = true;
  dontBuild = true;

  src = pkgs.requireFile {
    name = "ida-pro_94_x64linux.run";
    hash = "sha256-6rtkw8hJ04WHWVWDWenOvPF+KpG8xgUjUz34uERiqlQ=";
    message = ''
      Please download the IDA Pro installer manually and add it to the nix-store with:
        nix store add --hash-algo sha256 --mode flat ida-pro_94_x64linux.run
    '';
  };

  nativeBuildInputs = with pkgs; [
    makeWrapper
    copyDesktopItems
    autoPatchelfHook
    qt6.wrapQtAppsHook
    bbe
  ];

  buildInputs = with pkgs; [
    stdenv.cc.cc.lib
    glibc
    libx11
    libxext
    libxrender
    qt6.qtbase
    qt6.qtwayland
    python3
    python3Packages.rpyc
    gtk3
    openssl
  ];

  qtWrapperArgs = [
    "--set QT_QPA_PLATFORM xcb"
    "--set PYTHONHOME ${pkgs.python3}"
    "--prefix QT_QPA_PLATFORMTHEME : kde"
    "--prefix QT_PLUGIN_PATH : $out/plugins/platforms"
  ];

  installPhase = ''
    runHook preInstall

    # installer (annoyingly) doesn't use --prefix for some things
    HOME="$TMPDIR/home"
    mkdir -p $HOME

    # Invoke the installer with the dynamic loader directly, avoiding the need
    # to copy it to fix permissions and patch the executable.
    "$(cat $NIX_CC/nix-support/dynamic-linker)" $src --mode unattended --debuglevel 4 --prefix $out

    # add appico.png to icon path
    install -Dm644 $out/appico.png $out/share/icons/hicolor/128x128/apps/ida-pro.png

    runHook postInstall
  '';

  postInstall = ''
    mkdir -p $out/bin
    ln -s $out/ida $out/bin/ida
    ln -s $out/idat $out/bin/idat
    ln -s $out/idapyswitch $out/bin/idapyswitch

    rm -f $out/appico.png
    rm $out/{uninstall*,Uninstall*}

    cp ${hexraysCert} $out/hexrays.crt
  '';

  preFixup = ''
    addAutoPatchelfSearchPath $out
  '';

  postFixup = lib.concatMapStrings (
    patch:
    lib.concatMapStrings (path: ''
      if [ ! -f $out/${path} ]; then
        echo "expected patch target $out/${path} not found" >&2
        exit 1
      fi

      bbe -e 's/${hexToBbe patch.from}/${hexToBbe patch.to}/' $out/${path} -o $out/${path}.patched

      if cmp -s $out/${path} $out/${path}.patched; then
        echo "expected patch from-bytes ${patch.from} not found" >&2
        rm $out/${path}.patched
        exit 1
      fi

      mv $out/${path}.patched $out/${path}
    '') patch.paths
  ) patches;
  # + ''
  #   $out/bin/idapyswitch --force-path "${pkgs.python3}/lib/libpython${pkgs.python3.pythonVersion}.so"

  #   code=$?
  #   if [ $code -ne 0 ]; then
  #     echo "idapyswitch failed with code $code" >&2
  #     exit 1
  #   fi
  # '';

  desktopItems = [
    (pkgs.makeDesktopItem {
      name = "ida-pro";
      desktopName = "IDA Pro";
      genericName = "Interactive Disassembler Professional";
      comment = finalAttrs.meta.description;
      icon = "ida-pro";
      exec = "ida";
      categories = [ "Development" ];
      startupWMClass = "IDA";
    })
  ];

  meta = {
    description = "A powerful disassembler, decompiler and a versatile debugger.";
    homepage = "https://hex-rays.com/ida-pro";
    platforms = lib.platforms.linux;
    maintainers = with lib.maintainers; [ aoqia ];
    mainProgram = "ida";
  };
})
