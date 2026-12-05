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
    #FIXME: avoid pulling explicit patchelf after resolving https://github.com/NixOS/patchelf/pull/672
    (patchelf.overrideAttrs (
      finalAttrs: previousAttrs: {
        version = "0.15.2";
        src = fetchurl {
          url = "https://github.com/NixOS/patchelf/releases/download/${finalAttrs.version}/patchelf-${finalAttrs.version}.tar.bz2";
          hash = "sha256-F3RfVkFZyOIo/EEtplogSLhGxLa0Igt3y/IkFuAvLXw=";
        };
      }
    ))
    autoPatchelfHook
    bbe
    makeWrapper
    qt6.qtbase
    qt6.wrapQtAppsHook
  ];

  buildInputs = with pkgs; [
    # Deps taken from `ida-free`
    cairo
    dbus
    fontconfig
    freetype
    glib
    gtk3
    libdrm
    libGL
    libice
    libkrb5
    libsecret
    libsm
    libunwind
    libx11
    libxau
    libxcb
    libxcb-image
    libxcb-keysyms
    libxcb-render-util
    libxcb-wm
    libxcb-cursor
    libxext
    libxi
    libxkbcommon
    libxrender
    libxtst
    openssl
    stdenv.cc.cc
    zlib

    # IDA Python REPL
    python3
    python3Packages.rpyc
  ];

  runtimeDependencies = finalAttrs.buildInputs;

  qtWrapperArgs = [
    "--set QT_QPA_PLATFORM xcb"
    "--set PYTHONHOME ${pkgs.python3}"
    "--prefix QT_PLUGIN_PATH : $out/plugins/platforms"
  ];

  # NOTE: Taken from `ida-free` package
  # IDA comes with its own Qt6, some dependencies are missing in the installer.
  autoPatchelfIgnoreMissingDeps = [
    "libQt6Network.so.6"
    "libQt6EglFSDeviceIntegration.so.6"
    "libQt6WaylandEglClientHwIntegration.so.6"
    "libQt6WaylandCompositor.so.6"
    "libQt6WlShellIntegration.so.6"
  ];

  installPhase = ''
    runHook preInstall

    mkdir -p $out/bin $out/lib $out/opt
    mkdir -p $out/.local/share/applications

    # IDA depends on quite some things extracted by the runfile, so first extract everything
    # into $out/opt, then remove the unnecessary files and directories.
    IDADIR=$out/opt/${finalAttrs.pname}-${finalAttrs.version}

    # The installer doesn't honor `--prefix` in all places,
    # thus needing to set `HOME` here.
    HOME=$out

    # Invoke the installer with the dynamic loader directly, avoiding the need
    # to copy it to fix permissions and patch the executable.
    $(cat $NIX_CC/nix-support/dynamic-linker) $src --mode unattended --prefix $IDADIR

    # Remove unused uninstall scripts.
    rm $IDADIR/{uninstall*,Uninstall*}

    # Run patches.
    ${lib.concatMapStrings (
      patch:
      lib.concatMapStrings (path: ''
        if [ ! -f $IDADIR/${path} ]; then
          echo "expected patch target $IDADIR/${path} not found" >&2
          exit 1
        fi

        bbe -e 's/${hexToBbe patch.from}/${hexToBbe patch.to}/' $IDADIR/${path} -o $IDADIR/${path}.patched

        if cmp -s $IDADIR/${path} $IDADIR/${path}.patched; then
          echo "expected patch from-bytes ${patch.from} not found" >&2
          rm $IDADIR/${path}.patched
          exit 1
        fi

        mv $IDADIR/${path}.patched $IDADIR/${path}
      '') patch.paths
    ) patches}

    # Copy the exported libraries to the output.
    cp $IDADIR/libida.so $out/lib

    # Some libraries come with the installer.
    addAutoPatchelfSearchPath $IDADIR

    ln -s $IDADIR/ida $out/bin/ida
    ln -s $IDADIR/idat $out/bin/idat
    ln -s $IDADIR/idapyswitch $out/bin/idapyswitch

    # runtimeDependencies don't get added to non-executables, and openssl is needed for cloud decompilation.
    patchelf --add-needed libcrypto.so $IDADIR/libida.so

    mv $out/.local/share $out
    rm -r $out/.local

    # Move the lumen cert to the ida dir
    cp ${hexraysCert} $IDADIR/hexrays.crt

    # Setup IDA Python
    # $IDADIR/idapyswitch --force-path "${pkgs.python3}/lib/libpython${pkgs.python3.pythonVersion}.so"
    # code=$?
    # if [ $code -ne 0 ]; then
    #   echo "idapyswitch failed with code $code" >&2
    #   exit 1
    # fi

    runHook postInstall
  '';

  meta = {
    changelog = "https://hex-rays.com/products/ida/news/";
    description = "A powerful disassembler, decompiler and a versatile debugger.";
    homepage = "https://hex-rays.com/ida-pro";
    license = lib.licenses.unfree;
    mainProgram = "ida";
    maintainers = with lib.maintainers; [ aoqia ];
    platforms = lib.platforms.linux;
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
  };
})
