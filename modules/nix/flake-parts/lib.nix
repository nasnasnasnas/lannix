{
  inputs,
  lib,
  ...
}: let
  # CPython 3.14.11 made python3.doc unbuildable: Doc/conf.py points
  # html_search_scorer at a path relative to Doc/, but sphinx-hook runs
  # sphinx-build from the source root. NixOS pulls python3.doc into every
  # system path that has python3 (extraOutputsToInstall), so this breaks each
  # host. Mirrors the upstream fix (https://github.com/NixOS/nixpkgs/pull/607275,
  # backported to release-26.11 by https://github.com/NixOS/nixpkgs/pull/609762):
  # https://github.com/NixOS/nixpkgs/issues/607229
  # The nixos-26.11 channel head is still a349d4b3 (2026-12-09), which predates
  # it. Remove this overlay once the nixpkgs input moves past the backport; it is
  # identical to the upstream value, so leaving it in place is harmless.
  # Only passthru.doc is replaced; python3's own derivation is unchanged.
  pythonDocSearchScorerOverlay = _final: prev: {
    python3 = prev.python3.overrideAttrs (_: {
      passthru = prev.python3.passthru // {
        doc = prev.python3.doc.overrideAttrs (_: {
          preBuildSphinx =
            if prev.python3.pythonAtLeast "3.14"
            then "ln -s Doc/tools tools"
            else null;
        });
      };
    });
  };
in {
  # Helper functions for creating system / home-manager configurations

  options.flake.lib = lib.mkOption {
    type = lib.types.attrsOf lib.types.unspecified;
    default = {};
  };

  config.flake.lib = {
    # Wrap a stdenv with `-march=${arch}` via cc-wrapper.
    archStdenv = arch: pkgs: baseStdenv:
      pkgs.stdenvAdapters.withCFlags ["-march=${arch}"] baseStdenv;

    # Override a package (and selected deps) to compile C/C++ with `-march=${arch}`
    # while keeping all other dependencies on cache.nixos.org.
    withArch = arch: pkgs: pkg: deps: let
      stdenv = inputs.self.lib.archStdenv arch pkgs pkgs.stdenv;
      overrideDeps = builtins.mapAttrs (_: dep: dep.override {inherit stdenv;}) deps;
    in
      pkg.override ({inherit stdenv;} // overrideDeps);

    # Override a Rust package to compile Rust with `-C target-cpu=${arch}` and
    # C/C++ build-script deps with `-march=${arch}`.
    withRustArch = arch: pkgs: pkg: let
      stdenv = inputs.self.lib.archStdenv arch pkgs pkgs.stdenv;
      hasStdenvOverride = pkg ? override && (pkg.override.__functionArgs or {}) ? stdenv;
      base =
        if hasStdenvOverride
        then pkg.override {inherit stdenv;}
        else pkg;
      appendFlag = prev: flag:
        lib.concatStringsSep " "
        (lib.filter (s: s != "") [prev flag]);
    in
      base.overrideAttrs (old: let
        oldEnv = old.env or {};
      in {
        env =
          oldEnv
          // {
            RUSTFLAGS = appendFlag (oldEnv.RUSTFLAGS or "") "-C target-cpu=${arch}";
          }
          // lib.optionalAttrs (!hasStdenvOverride) {
            NIX_CFLAGS_COMPILE = appendFlag (oldEnv.NIX_CFLAGS_COMPILE or "") "-march=${arch}";
          };
      });

    mkNixos = system: name: {
      ${name} = inputs.nixpkgs.lib.nixosSystem {
        modules = [
          inputs.self.modules.nixos.${name}
          inputs.self.modules.nixos.host-dns
          inputs.self.modules.nixos.server-observability
          inputs.self.modules.nixos.postgres-puppy
          inputs.self.modules.nixos.nix-cache
          inputs.self.modules.nixos.lix
          {nixpkgs.hostPlatform = lib.mkDefault system;}
          ({pkgs, ...}: {
            networking.hostName = name;

            # TODO: move these to somewhere that isn't here
            nix.settings.experimental-features = ["nix-command" "flakes"];
            nixpkgs.overlays = [
              pythonDocSearchScorerOverlay
              (final: _prev:
                (inputs.self.packages.${system} or {})
                // {
                  unstable = import inputs.nixpkgs-unstable {
                    inherit (final) config;
                    system = pkgs.stdenv.hostPlatform.system;
                  };

                  master = import inputs.nixpkgs-master {
                    inherit (final) config;
                    system = pkgs.stdenv.hostPlatform.system;
                  };
                })
            ];
            
            environment.enableAllTerminfo = true;

            nixpkgs.config.allowUnfree = true;
            nixpkgs.config.nvidia.acceptLicense = true;
            nixpkgs.config.permittedInsecurePackages = [
              "olm-3.2.16"
              "firefox-esr-140-bin-unwrapped-140.17.0esr" # zotero
            ];
          })
        ];
      };
    };

    mkDarwin = system: name: {
      ${name} = inputs.nix-darwin.lib.darwinSystem {
        modules = [
          inputs.self.modules.darwin.nix-cache
          inputs.self.modules.darwin.lix
          inputs.self.modules.darwin.${name}
          {nixpkgs.hostPlatform = lib.mkDefault system;}
          ({pkgs, ...}: {
            networking.hostName = name;
            # TODO: move these to somewhere that isn't here
            nix.settings.experimental-features = ["nix-command" "flakes"];
            nixpkgs.config.allowUnfree = true;
            nixpkgs.overlays = [
              (final: _prev:
                (inputs.self.packages.${system} or {})
                // {
                  unstable = import inputs.nixpkgs-unstable {
                    inherit (final) config;
                    system = pkgs.stdenv.hostPlatform.system;
                  };

                  master = import inputs.nixpkgs-master {
                    inherit (final) config;
                    system = pkgs.stdenv.hostPlatform.system;
                  };
                })
            ];
          })
        ];
      };
    };

    mkHomeManager = system: name: {
      ${name} = inputs.home-manager.lib.homeManagerConfiguration {
        pkgs = inputs.nixpkgs.legacyPackages.${system};
        modules = [
          inputs.self.modules.homeManager.${name}
          {nixpkgs.config.allowUnfree = true;}
        ];
      };
    };
  };
}
