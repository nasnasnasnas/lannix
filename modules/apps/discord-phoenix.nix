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
      # Discord Phoenix alpha build (X-AppImage-Version) from sunbird.tools'
      # mirror. The site publishes the SHA-256; compare it when bumping.
      version = "0.1.0.2383";

      phoenix = pkgs.fetchurl {
        url = "https://dl.redeem.saarland/desktop/gef01fa9/linux-x64.AppImage";
        hash = "sha256-fnaAoyiDIgMgkk+hsIZiS0HeIwP44hjSH4ZyP8kW01k=";
      };

      # Sunbird's runtime loader for x86-64 Linux. Upstream only publishes
      # CRC-32s in version.json, so this SHA-256 was taken from the same file
      # (CRC 3987481335 matches version.json for 2026.12.04.2002-49ae9ed).
      sunbirdLoader = pkgs.fetchurl {
        url = "https://assets.sunbird.tools/plugins/libphoenix-linux-x86_64.so";
        hash = "sha256-QCCnnICezAJvqhYnePQAVzV3ejwpVBQAwBF2z6Up7Ls=";
      };

      extracted = pkgs.appimageTools.extract {
        pname = "discord-phoenix";
        inherit version;
        src = phoenix;
      };
    in
    {
      # The AppImage payload runs inside an FHS environment (its binary links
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
          install -Dm644 ${extracted}/com.discord.libdiscord.png \
            $out/share/icons/hicolor/256x256/apps/com.discord.libdiscord.png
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
        icon = "com.discord.libdiscord";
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
