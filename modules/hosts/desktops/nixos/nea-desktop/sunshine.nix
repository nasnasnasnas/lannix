{inputs, ...}: {
  flake.modules.nixos.nea-desktop = {
    config,
    pkgs,
    lib,
    ...
  }: let
    astrohybrid = inputs.self.packages.${pkgs.stdenv.hostPlatform.system}.astrohybrid;
    # The RX 9070 XT, and a connector on it with nothing plugged in.
    gpu = "0000:03:00.0";
    connector = "DP-1";

    edid =
      pkgs.runCommand "virtual-4k-edid" {
        nativeBuildInputs = [pkgs.python3];
      } ''
        python3 ${./_virtual-4k-edid.py} > $out
      '';

    # Forces the empty connector on with a 4K EDID, so Niri sees a monitor.
    virtualDisplay = pkgs.writeShellApplication {
      name = "virtual-display";
      runtimeInputs = [pkgs.coreutils pkgs.diffutils config.systemd.package];
      text = ''
        shopt -s nullglob
        connectors=(/sys/bus/pci/devices/${gpu}/drm/card*/card*-${connector})
        if [ "''${#connectors[@]}" -ne 1 ]; then
          echo "${connector} not found on ${gpu}" >&2
          exit 1
        fi
        sys="''${connectors[0]}"
        card="$(basename "$(dirname "$sys")")"
        override="/sys/kernel/debug/dri/''${card#card}/${connector}/edid_override"

        case "$1" in
          on)
            # Piped because sysfs reports size 0, which cmp treats as different.
            # shellcheck disable=SC2002
            if [ "$(cat "$sys/status")" = connected ] && ! cat "$sys/edid" | cmp -s ${edid} -; then
              echo "a monitor is plugged into ${connector}; not overriding it" >&2
              exit 1
            fi
            cat ${edid} > "$override"
            echo on > "$sys/status"
            ;;
          off)
            # The kernel only accepts "reset" without a newline.
            printf reset > "$override"
            echo detect > "$sys/status"
            # amdgpu can keep reporting the emulated monitor after detection.
            if [ "$(cat "$sys/status")" = connected ]; then
              echo off > "$sys/status"
            fi
            ;;
        esac
        # Writing status sends no hotplug event; this makes Niri rescan.
        udevadm trigger --action=change --name-match="/dev/dri/$card"
      '';
    };

    displayOn = pkgs.writeShellApplication {
      name = "virtual-display-on";
      runtimeInputs = [pkgs.coreutils pkgs.jq config.systemd.package config.programs.niri.package];
      text = ''
        systemctl start virtual-display.service
        # Sunshine picks its monitor right after this returns.
        for _ in $(seq 50); do
          if niri msg -j outputs | jq -e '."${connector}".logical != null' >/dev/null; then
            exit 0
          fi
          sleep 0.2
        done
        echo "Niri did not enable ${connector}" >&2
        systemctl stop virtual-display.service
        exit 1
      '';
    };
    prep-cmd = [
      {
        do = lib.getExe displayOn;
        undo = "${config.systemd.package}/bin/systemctl stop virtual-display.service";
      }
    ];
  in {
    environment.systemPackages = [astrohybrid];

    systemd.services.virtual-display = {
      description = "Virtual 4K monitor on ${connector}";
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        ExecStart = "${lib.getExe virtualDisplay} on";
        ExecStop = "${lib.getExe virtualDisplay} off";
      };
    };
    security.polkit.extraConfig = ''
      polkit.addRule(function(action, subject) {
        if (action.id == "org.freedesktop.systemd1.manage-units" &&
            action.lookup("unit") == "virtual-display.service" &&
            subject.user == "nea") {
          return polkit.Result.YES;
        }
      });
    '';

    # Sunshine emulates DualSense pads through uhid. Its udev rule only applies
    # once the module is loaded.
    boot.kernelModules = ["uhid"];

    services.sunshine = {
      enable = true;
      openFirewall = true;
      # Sends every new frame once. Upstream samples the screen with its own timer,
      # which now and then repeats a frame and skips the next.
      package = pkgs.sunshine.overrideAttrs (old: {
        patches = (old.patches or []) ++ [./_sunshine-capture-every-frame.patch];
      });
      # Only for the setcap wrapper; its capabilities are replaced below.
      capSysAdmin = true;
      settings = {
        sunshine_name = "nea-desktop";
        # Logs how long frames take from capture to sending.
        min_log_level = "debug";
        # Niri implements wlr-screencopy, so no CAP_SYS_ADMIN is needed.
        capture = "wlr";
        output_name = connector;
        adapter_name = "/dev/dri/by-path/pci-${gpu}-render";
        origin_web_ui_allowed = "pc";
      };
      applications.apps = [
        {
          name = "Astro Bot";
          cmd = "${astrohybrid}/bin/astrohybrid-stream";
          inherit prep-cmd;
        }
        {
          name = "Astro Bot (record)";
          cmd = "${astrohybrid}/bin/astrohybrid-record";
          inherit prep-cmd;
        }
        {
          name = "Virtual Desktop";
          inherit prep-cmd;
        }
      ];
    };
    # Lets Sunshine convert frames at high GPU priority, so a game that fills the
    # GPU does not hold the stream back.
    security.wrappers.sunshine.capabilities = lib.mkForce "cap_sys_nice+p";
    systemd.user.services.sunshine.unitConfig.ConditionUser = "nea";
  };
}
