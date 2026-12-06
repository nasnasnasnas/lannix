{inputs, ...}: {
  perSystem = {
    pkgs,
    lib,
    system,
    ...
  }: {
    # Sable enables Chromium's AcceleratedVideoEncoder and its settings.json
    # defaults hardwareVideoEncode to true, but electron-unwrapped's runtime
    # path omits libva. Chromium's va_stubs dlopens "libva.so.2" by bare
    # soname, which resolves nowhere outside an FHS sandbox on NixOS, so the
    # GPU process logs "dlopen(libva.so.2) failed" and every encode silently
    # falls back to software.
    #
    # symlinkJoin, not overrideAttrs: sable-desktop's buildPhase runs
    # `pnpm electron package`, so an overrideAttrs rebuild re-runs it for a
    # change that only touches the wrapper. This reuses the built package and
    # re-wraps its binary in ~2s.
    #
    # libva.out, not bare libva: the package declares outputs [ "dev" "out" ],
    # so bare `libva` is the -dev output and carries no libva.so.2.
    #
    # Fixes on nixpkgs#569737; drop this once it lands in the pinned nixpkgs.
    packages.sable =
      if pkgs.stdenv.hostPlatform.isLinux
      then
        pkgs.symlinkJoin {
          name = "sable-desktop-vaapi";
          paths = [inputs.sable.packages.${system}.sable-desktop];
          nativeBuildInputs = [pkgs.makeWrapper];
          postBuild = ''
            wrapProgram $out/bin/sable \
              --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [pkgs.libva.out]}
          '';
        }
      else inputs.sable.packages.${system}.sable-desktop;
  };
}
