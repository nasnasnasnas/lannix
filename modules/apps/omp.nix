{ inputs, ... }: {
  perSystem = { pkgs, ... }: let
    system = pkgs.stdenv.hostPlatform.system;
    emnapiVersion = "2.0.0-beta.3";
    emnapiKey = "emnapi@${emnapiVersion}";
    # Upstream omp 19.8.15 added emnapi to bun.lock but omitted it from
    # nix/bun.nix, so bun install tries to fetch it from npm inside the Nix
    # sandbox. Append the missing cache entry until upstream regenerates it.
    upstreamSource = inputs.omp.outPath;
    upstreamBunNix = upstreamSource + "/nix/bun.nix";
    upstreamHasEmnapi =
      (import upstreamBunNix {
        inherit (pkgs) copyPathToStore fetchFromGitHub fetchgit fetchurl;
      })
      ? "${emnapiKey}";
    legacyVirtualModule =
      upstreamSource + "/packages/coding-agent/scripts/legacy-pi-virtual-module.ts";
    # Upstream's browser wasm artifact is gitignored and only built by its
    # release pipeline, while the legacy Pi registry imports every package
    # export. Skip the .wasm export in the Nix build until upstream ships it.
    needsWasmExportSkip =
      !(builtins.pathExists (upstreamSource + "/packages/natives/native/pi_natives.wasm32-wasip1.wasm"))
      && pkgs.lib.hasInfix "\"./wasm.wasm\""
        (builtins.readFile (upstreamSource + "/packages/natives/package.json"))
      && !(pkgs.lib.hasInfix "subpath.endsWith(\".wasm\")"
        (builtins.readFile legacyVirtualModule));
    bun2nix = inputs.bun2nix.packages.${system}.bun2nix;
  in {
    # Figma's remote MCP server only registers catalog clients by name, so omp
    # identifies as opencode during OAuth client registration (see the patch).
    packages.omp = inputs.omp.packages.${system}.default.overrideAttrs (old: {
      bunDeps =
        if upstreamHasEmnapi
        then old.bunDeps
        else
          pkgs.symlinkJoin {
            name = "omp-bun-cache";
            paths = [
              old.bunDeps
              (bun2nix.fetchBunDeps {
                bunNix = {fetchurl, ...}: {
                  ${emnapiKey} = fetchurl {
                    url = "https://registry.npmjs.org/emnapi/-/emnapi-${emnapiVersion}.tgz";
                    hash = "sha512-Qf19h1+9LJgSYHMnQ2Us11AlAH9OaRlg9d3LBrP+4VirfbTcy3W9+muJUPFmmKx8K5kqfS58XuYY9wAJJXIAzQ==";
                  };
                };
              })
            ];
          };
      patches = (old.patches or [ ])
        ++ pkgs.lib.optional needsWasmExportSkip ./omp-skip-wasm-export.patch;
    });
  };
}
