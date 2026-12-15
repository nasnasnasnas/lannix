# Native Polyphony package for Lavender's Linux profile; no Flatpak runtime required.
# Playback requires a paid Apple Music subscription. Keep the Orchestrator
# revision in polyphony/_orchestrator.nix aligned with python3-orchestrator.json.
{ ... }: {
  perSystem = { pkgs, lib, ... }: {
    packages = lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
      polyphony =
        let
          python = pkgs.python3;
          rev = "108d4e5eb40fb7de6c682a519f80d6187e49a30f";
          orchestrator = pkgs.callPackage ./polyphony/_orchestrator.nix { polyphonyRev = rev; };
          discord-rpc = python.pkgs.buildPythonPackage {
            pname = "discord-rpc";
            version = "0-unstable-43beada";
            pyproject = true;
            src = pkgs.fetchFromGitHub {
              owner = "Senophyx";
              repo = "Discord-RPC";
              rev = "43beada1f1cc0c7cd2c4c2f53ab0672133a86dea";
              hash = "sha256-8wHZ7ydXPGtH3Wyf9w+7d9bQ31Llr9v6rm8Ngw9qqak=";
            };
            build-system = [ python.pkgs.setuptools ];
            pythonImportsCheck = [ "discordrpc" ];
          };
          pythonEnv = python.withPackages (ps: [
            ps.pygobject3
            ps.pylast
            discord-rpc
            orchestrator
          ]);
        in
        pkgs.stdenv.mkDerivation {
          pname = "polyphony";
          version = "2";
          src = pkgs.fetchgit {
            url = "https://gitlab.gnome.org/jannuary/polyphony.git";
            inherit rev;
            hash = "sha256-GLibgOJub0P2OIA/2DD8pdjnq+iEl9qhOqH8f0AcM4g=";
          };
          patches = [
            ./polyphony/mpris-live-position.patch
            ./polyphony/queue-row-batches.patch
          ];
          postPatch = ''
            # Meson can pick its own Python, which lacks the app's modules.
            substituteInPlace src/polyphony.in \
              --replace-fail '#!@PYTHON@' '#!${pythonEnv}/bin/python3'
            # XDG_DATA_HOME is optional outside Flatpak; GLib supplies its default.
            substituteInPlace src/main.py \
              --replace-fail "Path(os.getenv('XDG_DATA_HOME'))" \
                "Path(GLib.get_user_data_dir())"
          '';

          nativeBuildInputs = with pkgs; [
            meson
            ninja
            pkg-config
            gettext
            blueprint-compiler
            desktop-file-utils
            wrapGAppsHook4
            gobject-introspection
          ];
          buildInputs = with pkgs; [
            gtk4
            libadwaita
            webkitgtk_6_0
            libsecret
            libsoup_3
            libglycin
            libglycin-gtk4
            # Glycin's setup hook adds decoder configs to the app's XDG_DATA_DIRS.
            glycin-loaders
            glib-networking
            gst_all_1.gstreamer
            gst_all_1.gst-plugins-base
            gst_all_1.gst-plugins-good
            gst_all_1.gst-plugins-bad
            gst_all_1.gst-libav
            # gtk4paintablesink for motion artwork; only that crate is needed.
            (gst_all_1.gst-plugins-rs.override { plugins = [ "gtk4" ]; })
            pythonEnv
          ];
          preFixup = ''
            gappsWrapperArgs+=(
              --set POLYPHONY_ORCHESTRATOR_ASSETS "${orchestrator}/share/orchestrator"
            )
            # Python otherwise recompiles every module on each start.
            ${pythonEnv.interpreter} -m compileall -q --invalidation-mode unchecked-hash \
              "$out/share/polyphony/polyphony"
          '';

          meta = {
            description = "GNOME Apple Music player";
            homepage = "https://gitlab.gnome.org/jannuary/polyphony";
            license = lib.licenses.gpl3Plus;
            mainProgram = "polyphony";
            platforms = [
              "x86_64-linux"
              "aarch64-linux"
            ];
          };
        };
    };
  };
}
