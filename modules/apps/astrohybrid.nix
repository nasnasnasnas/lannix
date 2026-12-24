{...}: {
  perSystem = {
    pkgs,
    lib,
    ...
  }: let
    # The game's menus use console system fonts. The Windows release ships Noto
    # substitutes under these names; the Linux one does not. nixpkgs has the
    # non-CJK families only as variable fonts, so cut out the weights.
    fonts =
      pkgs.runCommand "astrohybrid-fonts" {
        nativeBuildInputs = [pkgs.python3Packages.fonttools];
      } ''
        src=${pkgs.noto-fonts}/share/fonts/noto
        out_dir=$out/share/fonts/noto
        mkdir -p $out_dir
        cut() {
          fonttools varLib.instancer "$src/$1.ttf" wght=$2 wdth=100 --static --quiet -o "$out_dir/$3.ttf"
        }
        for weight in Light:300 Regular:400 Medium:500 Bold:700; do
          name=''${weight%:*}
          value=''${weight#*:}
          for family in NotoSans NotoSansArabic NotoSansThai NotoSansMono; do
            cut $family $value $family-$name
          done
          italic=''${name}Italic
          cut NotoSans-Italic $value NotoSans-''${italic/Regular/}
          ln -s ${pkgs.noto-fonts-cjk-sans-static}/share/fonts/opentype/noto-cjk/NotoSansCJK-$name.ttc $out_dir/
        done
        # Where the in-game overlay looks for its CJK font.
        ln -s noto $out/share/fonts/noto-cjk
      '';
    # The release is a prebuilt tree that writes its builds, saves and logs next
    # to itself, so it stays in a writable directory and only its runtime
    # environment is packaged.
    fhs = pkgs.buildFHSEnv (pkgs.appimageTools.defaultFhsEnvArgs
      // {
        pname = "astrohybrid-fhs";
        version = "1";
        targetPkgs = p: [p.icu p.python3 p.vulkan-loader p.pipewire p.pulseaudio p.libxkbcommon p.wayland p.libdecor p.hidapi fonts];
        profile = "export ANYPS5_SYSTEM_FONTS=/usr/share/fonts/noto";
        runScript = "env";
      });
    findRelease = ''
      # Built from ~/src/pcportastrobot (branch nea) by nea/package.sh.
      dir="''${ASTROHYBRID_DIR:-$HOME/Games/AstroHybrid-nea}"
      if [ ! -x "$dir/AstroHybrid" ]; then
        echo "AstroHybrid not found in $dir; set ASTROHYBRID_DIR" >&2
        exit 1
      fi
      cd "$dir"
      # Turns off the self-updater, which would replace this build with a release.
      export RECOMPLAUNCHER=1
    '';
    launcher = pkgs.writeShellApplication {
      name = "astrohybrid";
      text = ''
        ${findRelease}
        exec ${lib.getExe fhs} ./AstroHybrid "$@"
      '';
    };
    # Settings shared by streaming and shader preparation. The caches only match
    # when both use the same ones.
    gameSettings = ''
      # Same order as the launcher with its default lighting; setup decides
      # which of these builds exist.
      exe=AstroBot
      for variant in AstroBot-NonRT-SoftAssert AstroBot-NonRT; do
        if [ -f "Build/RunHybrid/$variant" ]; then
          exe="$variant"
          break
        fi
      done
      # Upscaling follows the launcher's setting.
      settings="$HOME/.config/astrohybrid/settings.json"
      fsr=0
      if [ -f "$settings" ]; then
        fsr=$(jq -r '.Fsr // "" | if . == "" then "0" else . end' "$settings")
      fi
    '';
    prepareShaders = pkgs.writeShellApplication {
      name = "astrohybrid-prepare-shaders";
      runtimeInputs = [pkgs.jq];
      text = ''
        ${findRelease}
        ${gameSettings}
        exec ${lib.getExe fhs} python3 Tools/linux/astrohybrid.py prepare --exe "$exe" \
          --env ASTROHYBRID_FSR "$fsr" "$@"
      '';
    };
    # The launcher's settings as arguments, one per line, named as its Backend.cs
    # does. Cheats, the window and the frame limit are left out.
    playerSettings = pkgs.writeText "astrohybrid-player-settings.jq" ''
      def flag($default): if . == null then $default elif . then "1" else "0" end;
      {
        ASTROHYBRID_PAD_MOTION: (.PadMotion | flag("1")),
        ASTROHYBRID_TILT_TOGGLE: (.TiltToggle | flag("0")),
        ASTROHYBRID_TILT_STRENGTH: (.TiltStrength // 100),
        ASTROHYBRID_TILT_INVERT_X: (.TiltInvertX | flag("0")),
        ASTROHYBRID_TILT_INVERT_Y: (.TiltInvertY | flag("0")),
        ASTROHYBRID_OVERLAY: (.OverlayMode // ""),
        ASTROHYBRID_CONTROL_CENTRE_KEY: (.ControlCentreKey // "F9"),
        ASTROHYBRID_CONTROL_CENTRE_BUTTON: (.ControlCentreButton // "guide"),
        ASTROHYBRID_PAD_PREFER: (.ControllerPref // "" | if . == "auto" then "" else . end),
        ASTROHYBRID_RUMBLE_SCALE: (.RumblePercent // 100),
        ASTROHYBRID_DS_WIRELESS_HAPTICS: (.DsWirelessHaptics | flag("0")),
        ASTROHYBRID_DS_WIRELESS_SPEAKER: (.DsWirelessSpeaker | flag("0")),
        ASTROHYBRID_DS_SPEAKER_VOLUME: (.DsSpeakerVolume // 100),
        APS5_PAD_TRIGGER_STATE: (.TriggerState | flag("1")),
        ASTROHYBRID_LOW_LATENCY: (.LowLatency | flag("0")),
        ASTROHYBRID_SKIP_INTRO: (.SkipIntro | flag("0")),
        ASTROHYBRID_SKIP_TO_TITLE: (.SkipToTitle | flag("0")),
        ASTROHYBRID_TROPHY_NOTIFICATIONS: (.TrophyNotifications | flag("1")),
        ASTROHYBRID_TROPHY_POSITION: (.TrophyNotificationPosition // ""),
        ASTROHYBRID_TROPHY_DURATION: (.TrophyNotificationDuration // ""),
        ASTROHYBRID_TROPHY_SIZE: (.TrophyNotificationSize // ""),
        ASTROHYBRID_TROPHY_SOUND: (.TrophyNotificationSound | flag("1")),
        ASTROHYBRID_TROPHY_VOLUME: (.TrophyNotificationVolume // "")
      }
      | to_entries[] | select(.value != "") | "--env", .key, (.value | tostring)
    '';
    # What the launcher's Play button runs, fixed to 4K60. --direct-audio is left
    # out: it pins the game to one sink and would bypass Sunshine's capture sink.
    stream = pkgs.writeShellApplication {
      name = "astrohybrid-stream";
      runtimeInputs = [pkgs.jq];
      text = ''
        ${findRelease}
        ${gameSettings}
        player=()
        if [ -f "$settings" ]; then
          mapfile -t player < <(jq -r -f ${playerSettings} "$settings")
        fi
        export SDL_APP_ID=astrobot-stream
        export SDL_VIDEO_DRIVER=wayland
        exec ${lib.getExe fhs} python3 Tools/linux/astrohybrid.py run --hybrid --exe "$exe" \
          --env KYTY_GPU_WIDTH 3840 \
          --env KYTY_GPU_HEIGHT 2160 \
          --env KYTY_GPU_FULLSCREEN 1 \
          --env KYTY_GPU_PRESENT_MODE Mailbox \
          --env ASTROHYBRID_FPS_LIMIT 60 \
          --env ASTROHYBRID_GAME_SPEED 1 \
          --env ASTROHYBRID_FSR "$fsr" \
          --env DISABLE_VK_LAYER_VALVE_steam_fossilize_1 1 \
          "''${player[@]}" "$@"
      '';
    };
    pad = pkgs.writeShellApplication {
      name = "astrohybrid-pad";
      text = ''exec ${lib.getExe pkgs.python3} ${./_astrohybrid-pad.py} "$@"'';
    };
    # Streams the game and records the controller and every frame's time, to
    # find out what a slow spot is and to play it again. A game folder linked at
    # record-game is used instead of the usual one, to keep the real save out.
    record = pkgs.writeShellApplication {
      name = "astrohybrid-record";
      text = ''
        state="$HOME/.local/state/astrohybrid"
        out="$state/recordings/$(date +%Y-%m-%d_%H-%M-%S)"
        mkdir -p "$out"
        if [ -L "$state/record-game" ]; then
          ASTROHYBRID_DIR=$(readlink -f "$state/record-game")
          export ASTROHYBRID_DIR
        fi
        ${lib.getExe pad} record "$out/pad.bin" > "$out/pad.log" 2>&1 &
        exec ${lib.getExe stream} --env KYTY_FRAME_TIMES_LOG "$out/frames.csv" "$@"
      '';
    };
    desktopItem = pkgs.makeDesktopItem {
      name = "AstroHybrid";
      desktopName = "AstroHybrid";
      exec = "astrohybrid";
      categories = ["Game"];
    };
  in {
    packages = lib.optionalAttrs (pkgs.stdenv.hostPlatform.system == "x86_64-linux") {
      astrohybrid = pkgs.symlinkJoin {
        name = "astrohybrid";
        paths = [launcher stream record pad prepareShaders desktopItem];
        meta = {
          description = "Runtime wrappers for a local AstroHybrid release";
          homepage = "https://github.com/imnotsharingmyname/pcportastrobot";
          platforms = ["x86_64-linux"];
          mainProgram = "astrohybrid";
        };
      };
    };
  };
}
