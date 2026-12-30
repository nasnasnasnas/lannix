{inputs, ...}: {
  perSystem = {
    pkgs,
    lib,
    ...
  }: let
    inherit (lib.lists) findFirst head optional optionals;
    inherit (lib.strings) makeLibraryPath match;
    inherit (lib.trivial) importTOML;
    inherit (pkgs.stdenv.hostPlatform) isDarwin isLinux isx86_64;
    useX8664V3 = isLinux && isx86_64;

    ternSrc = inputs.tern;
    src = ternSrc;

    changelogVersion = findFirst (m: m != null) null (
      map (match "## ([0-9]+\\.[0-9]+\\.[0-9]+[^[:space:]]*)") (
        lib.splitString "\n" (builtins.readFile (ternSrc + "/app/tern/CHANGELOG.md"))
      )
    );
    version =
      if changelogVersion != null
      then head changelogVersion
      else (importTOML (ternSrc + "/Cargo.toml")).workspace.package.version;

    rustToolchain = (importTOML (ternSrc + "/rust-toolchain.toml")).toolchain;
    # sha256 of https://static.rust-lang.org/dist/<date>/channel-rust-nightly.toml.
    # When bumping the tern input and rust-toolchain.toml changes date, refresh:
    #   nix store prefetch-file https://static.rust-lang.org/dist/<date>/channel-rust-nightly.toml
    rustToolchainSha256 = "sha256-i0mrkMQ/hhONEe83hn/WkifA3/fNcY1UsOrEBGQjjR8=";
    toolchainDateMatch = match "nightly-([0-9]{4}-[0-9]{2}-[0-9]{2})" rustToolchain.channel;
    toolchainDate =
      if toolchainDateMatch == null
      then throw "tern: expected a dated nightly in rust-toolchain.toml, got ${rustToolchain.channel}"
      else head toolchainDateMatch;

    # Fenix fetches dated nightlies under the fixed name
    # channel-rust-nightly.toml. Fixed-output paths depend on name and hash,
    # so a warm store can silently reuse an old manifest if the toolchain
    # date is bumped without a new hash. Fetch the manifest here and verify
    # its date in preBuild; a clean store fails on the hash mismatch.
    rustManifest = pkgs.fetchurl {
      name = "channel-rust-nightly.toml";
      url = "https://static.rust-lang.org/dist/${toolchainDate}/channel-rust-nightly.toml";
      hash = rustToolchainSha256;
    };

    toolchain =
      (inputs.fenix.packages.${pkgs.stdenv.buildPlatform.system}.fromToolchainName {
        name = rustToolchain.channel;
        sha256 = rustToolchainSha256;
      }).minimalToolchain;

    rustPlatform = pkgs.makeRustPlatform {
      cargo = toolchain;
      rustc = toolchain;
    };

    buildRustPackage = rustPlatform.buildRustPackage.override {
      stdenv =
        if useX8664V3
        then
          pkgs.stdenvAdapters.withCFlags [ "-march=x86-64-v3" ]
            (pkgs.stdenvAdapters.useMoldLinker pkgs.stdenv)
        else if isLinux
        then pkgs.stdenvAdapters.useMoldLinker pkgs.stdenv
        else pkgs.stdenv;
    };

    linuxRuntimeLibs = optionals isLinux (
      with pkgs; [
        wayland
        libxkbcommon
        libxcb
        libx11
        vulkan-loader
        libglvnd
        libpulseaudio
        pipewire
        linux-pam
        webkitgtk_4_1
      ]
    );
  in {
    packages.tern = buildRustPackage (finalAttrs: {
      pname = "tern";
      inherit version src;

      cargoLock = {
        lockFile = ternSrc + "/Cargo.lock";
        outputHashes = {
          "etude-0.1.0" = "sha256-K669iQyQsvtsUBPRnwSOKy7oIhlGmrsjay2o++712So=";
          "omp-voice-19.8.15" = "sha256-7MeqUu1PbwJfJUlpciu4tEqqR6taqaR7cjH3KZslsIc=";
        };
      };

      nativeBuildInputs =
        [
          pkgs.cmake
          pkgs.patchelf
          pkgs.pkg-config
        ]
        ++ optionals isLinux [
          pkgs.addDriverRunpath
        ];

      buildInputs =
        [
          pkgs.oniguruma
          pkgs.sqlite
          pkgs.zstd
        ]
        ++ optional isDarwin pkgs.apple-sdk_15;

      # CMake is only invoked by Cargo build scripts.
      dontUseCmakeConfigure = true;

      # Match tools/build/package-tern.sh release features and the macOS
      # tray helper. --locked keeps Cargo on the vendored lockfile.
      cargoBuildFlags =
        [
          "--package"
          "tern"
          "--bin"
          "tern"
          "--locked"
        ]
        ++ optionals isDarwin [
          "--package"
          "tern-tray"
          "--bin"
          "tern-tray"
        ];

      buildNoDefaultFeatures = true;
      buildFeatures = [
        "tern/luau-jit"
        "tern/devtools"
      ];

      env =
        {
          CARGO_INCREMENTAL = "0";
          # Leave TERN_BUILD_COMMIT unset to disable self-updates.
          TERN_VERSION = finalAttrs.version;
        }
        // lib.optionalAttrs useX8664V3 {
          RUSTFLAGS = "-C target-cpu=x86-64-v3";
        };

      preBuild = ''
        manifest_date="$(sed -n 's/^date = "\(.*\)"$/\1/p' ${rustManifest})"
        if [ "$manifest_date" != "${toolchainDate}" ]; then
          echo "tern: cached Rust manifest date '$manifest_date' does not match rust-toolchain.toml '${toolchainDate}'" >&2
          echo "tern: refresh rustToolchainSha256 from https://static.rust-lang.org/dist/${toolchainDate}/channel-rust-nightly.toml" >&2
          exit 1
        fi
      '';

      # Tests require binary fixtures from cdn.stencil.so (`just assets`) and a GPU.
      doCheck = false;

      postInstall =
        ''
          mkdir --parents "$out/share/licenses/tern"
          install --mode=644 LICENSE THIRD-PARTY-NOTICES.txt --target-directory="$out/share/licenses/tern"
        ''
        + lib.optionalString isLinux ''
          mkdir --parents "$out/share/icons/hicolor/scalable/apps"
          install --mode=644 app/tern/assets/icon/tern.svg \
            "$out/share/icons/hicolor/scalable/apps/so.stencil.tern.svg"
        ''
        + lib.optionalString (isDarwin && pkgs.stdenv.buildPlatform.canExecute pkgs.stdenv.hostPlatform) ''
          mkdir --parents "$out/Applications"
          "$out/bin/tern" bundle \
            --exe "$out/bin/tern" \
            --helper "$out/bin/tern-tray" \
            --out "$out/Applications" \
            --version "$version"
          mkdir --parents "$out/Applications/Tern.app/Contents/Resources"
          install --mode=644 LICENSE THIRD-PARTY-NOTICES.txt \
            --target-directory="$out/Applications/Tern.app/Contents/Resources"
          rm --force "$out/bin/tern" "$out/bin/tern-tray"
          ln --symbolic ../Applications/Tern.app/Contents/MacOS/tern "$out/bin/tern"
        '';

      # Patch DT_RUNPATH rather than wrapping LD_LIBRARY_PATH so child shells
      # stay clean. In a store install Tern skips per-user desktop
      # integration, so run its own associations logic to generate the
      # launcher, tern:// URL handler, Open With entry, XFCE helper and icons
      # under the package's share tree.
      postFixup = lib.optionalString isLinux ''
        patchelf --add-rpath "${makeLibraryPath linuxRuntimeLibs}" "$out/bin/tern"
        addDriverRunpath "$out/bin/tern"

        tmp_home="$(mktemp -d)"
        HOME="$tmp_home" \
          XDG_DATA_HOME="$out/share" \
          XDG_CONFIG_HOME="$tmp_home/config" \
          XDG_CACHE_HOME="$tmp_home/cache" \
          XDG_STATE_HOME="$tmp_home/state" \
          "$out/bin/tern" register
      '';

      nativeInstallCheckInputs = [pkgs.versionCheckHook];
      doInstallCheck = true;

      meta = {
        description = "A native multiplexing terminal on the Stencil engine and design system";
        homepage = "https://stencil.so/tern";
        changelog = "https://github.com/stencil-hq/tern/blob/main/app/tern/CHANGELOG.md";
        license = lib.licenses.mit;
        mainProgram = "tern";
        # Only x86_64-linux is built and tested here; upstream PR #74 notes
        # the ARM outputs were not smoke-tested natively.
        platforms = ["x86_64-linux"];
      };
    });
  };

  # mkNixos exposes perSystem packages through the host's pkgs overlay.
  flake.modules.nixos.tern = {pkgs, ...}: {
    environment.systemPackages = [pkgs.tern];
  };
}
