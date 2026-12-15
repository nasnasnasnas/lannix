{
  ...
}:
{
  perSystem =
    {
      pkgs,
      lib,
      ...
    }:
    let
      # Use the Linux x86-64 client recommended by Sunbird's prerelease manifest:
      # https://assets.sunbird.tools/prerelease/discord.json
      # Discord's full.distro is a brotli-compressed tar of the unpacked client.
      version = "2.0.101321";

      phoenix = pkgs.fetchurl {
        url = "https://stable.dl2.discordapp.net/distro/phoenix/stable/linux/x64/${version}/full.distro";
        hash = "sha256-UMvHljG9H0JvAbd1MzwMLVeapOVlwifYu7X+OMYShXc=";
      };

      # Sunbird's prerelease loader 2026.12.13.2208-6e2a14fcb-pre.1797199733.
      # The URL rolls forward; this binary matches CRC-32 1133220015 in
      # https://assets.sunbird.tools/prerelease/version.json.
      sunbirdLoader = pkgs.fetchurl {
        url = "https://assets.sunbird.tools/prerelease/plugins/libphoenix-linux-x86_64.so";
        hash = "sha256-5/weCBCQSCToHVmQXyagXa+0BAdl3SfiZoQeyZPqLVs=";
      };

      # Phoenix no longer bundles a desktop icon. Use Sunbird's own artwork.
      sunbirdIcon = pkgs.fetchurl {
        url = "https://sunbird.tools/favicon.svg";
        hash = "sha256-WlPDiMRBnWC3s7iOrmoAgcq2UmmUJStxDKEhlwHqe8s=";
      };

      # appimageTools' wrapper execs $contents/AppRun, which the distro tar
      # no longer ships, so unpack it (dropping the files/ prefix and its
      # root-level delta manifest) and add that one-line launcher back.
      extracted =
        pkgs.runCommand "discord-phoenix-${version}-extracted"
          {
            nativeBuildInputs = with pkgs; [
              brotli
              gnutar
            ];
          }
          ''
            mkdir -p $out
            brotli -d -c ${phoenix} | tar -x -C $out --strip-components=1
            printf '#!/bin/sh\nhere="$(dirname "$(readlink -f "$0")")"\nexec "$here/bin/discord-phoenix" "$@"\n' > $out/AppRun
            chmod +x $out/AppRun
          '';
    in
    {
      # The client payload runs inside an FHS environment (its binary links
      # against /usr/lib libs and has no bundled copies). LD_PRELOAD is set with
      # `--setenv` inside bubblewrap rather than in a wrapper script, so the
      # loader is present in the environment Discord's own entry point sees.
      #
      # The loader reads its plugin home from a writable
      # $XDG_DATA_HOME/discord-phoenix/sunbird and its bundled plugin archive
      # from beside its own store path. Updates stay the user's: the store
      # copy carries no `version` stamp, so Sunbird's in-app "restart to
      # update" and launcher-refresh paths refuse to write into the Nix store
      # rather than failing halfway. Bump `version` and both hashes to update.
      packages.discord-phoenix = pkgs.appimageTools.wrapAppImage {
        pname = "discord-phoenix";
        inherit version;
        src = extracted;
        # libstdc++ is linked by the client and the CEF helper; libva is
        # dlopened for hardware video. alsa-lib, libpulseaudio,
        # libxkbcommon(-x11), libdrm, nss/nspr and cups are already in
        # appimageTools' default FHS set.
        extraPkgs =
          p:
          [
            p.stdenv.cc.cc.lib
            p.libva
          ]
          ++ (with p; [
            # Sunbird's tray icon is a Python 3 GTK/AppIndicator script.
            (python3.withPackages (ps: [ ps.pygobject3 ]))
            gobject-introspection
            gtk3
            libayatana-appindicator
          ]);
        # The loader is injected through LD_PRELOAD inside the sandbox, not by
        # the launcher script, so it reaches the interpreter before Phoenix's
        # own entry point.
        extraBwrapArgs = [
          "--setenv"
          "LD_PRELOAD"
          "${sunbirdLoader}"
          # Python's gi does not search the FHS env's lib64 on its own, and
          # Sunbird's tray indicator imports Gtk and its appindicator bindings.
          "--setenv"
          "GI_TYPELIB_PATH"
          "/usr/lib64/girepository-1.0"
        ];
        # Sunbird writes its locators and per-plugin storage into
        # $XDG_DATA_HOME/discord-phoenix/sunbird. It only creates the
        # directory once the runtime starts, which is too late for the first
        # saves, so create it before entering the sandbox.
        extraPreBwrapCmds = ''
          mkdir -p "''${XDG_DATA_HOME:-$HOME/.local/share}/discord-phoenix/sunbird"
        '';
        extraInstallCommands = ''
          install -Dm644 ${sunbirdIcon} $out/share/icons/hicolor/scalable/apps/sunbird.svg
        '';
        passthru = { inherit sunbirdLoader; };
        meta = {
          description = "Discord Phoenix alpha with the Sunbird client mod (plugins, themes, access gate)";
          homepage = "https://sunbird.tools/";
          license = lib.licenses.unfree;
          sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
          platforms = [ "x86_64-linux" ];
          mainProgram = "discord-phoenix";
        };
      };
    };

  flake.modules.nixos.discord-phoenix = { pkgs, ... }: {
    environment.systemPackages = [
      pkgs.discord-phoenix

      # Separate entry from regular Discord. No discord:// MimeType, so URL
      # handling stays with whatever already owns it.
      (pkgs.makeDesktopItem {
        name = "sunbird";
        desktopName = "Sunbird";
        genericName = "Discord Phoenix (modded)";
        comment = "Discord Phoenix with the Sunbird plugin loader";
        exec = "${pkgs.discord-phoenix}/bin/discord-phoenix %U";
        icon = "sunbird";
        terminal = false;
        startupWMClass = "com.discord.libdiscord";
        categories = [
          "Network"
          "InstantMessaging"
        ];
      })
    ];
  };
}
