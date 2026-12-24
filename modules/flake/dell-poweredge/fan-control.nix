{ config, ... }:
{
  flake.modules.nixos.dell-poweredge =
    {
      lib,
      config,
      pkgs,
      ...
    }:
    let
      cfg = config.services.dell-poweredge.fan-control;

      applyFanSpeedAsRoot = pkgs.writeShellApplication {
        name = "PowerEdge-Apply-Fan-Speed";
        runtimeInputs = with pkgs; [ ipmitool ];
        text = ''
          FANSPEED="$1"
          ipmitool raw 0x30 0x30 0x01 0x00
          ipmitool raw 0x30 0x30 0x02 0xFF "0x$(printf '%X\n' "$FANSPEED")"
        '';
      };
    in
    {
      options.services.dell-poweredge.fan-control = {
        enable = lib.mkEnableOption "Dell PowerEdge Fan Control";
        fanSpeedPercent = lib.mkOption {
          default = 15;
          example = 20;
          description = "The fan speed to use expressed as a positive whole number for the percentage.";
          type = lib.types.ints.between 0 100;
        };
        addShellAlias = lib.mkEnableOption "Add shell alias to set the fan speed at runtime";
      };

      config = lib.mkIf (cfg.enable) {
        systemd.services.fanControl = {
          enable = true;
          description = "Runs the PowerEdge fan control script for Dell Servers.";
          unitConfig = {
            Type = "simple";
          };
          serviceConfig = {
            ExecStart =
              let
                script = pkgs.writeShellApplication {
                  name = "PowerEdge-Fan-Control";
                  runtimeInputs = with pkgs; [ ipmitool ];
                  text = ''
                    FANSPEED=${toString cfg.fanSpeedPercent}
                    ipmitool raw 0x30 0x30 0x01 0x00
                    ipmitool raw 0x30 0x30 0x02 0xFF "0x$(printf '%X\n' "$FANSPEED")"
                  '';
                };
              in
              lib.getExe script;
          };
          wantedBy = [ "multi-user.target" ];
        };

        environment.shellAliases = lib.mkIf cfg.addShellAlias {
          set-fan-speed = "${lib.getExe (pkgs.writeShellApplication {
            name = "PowerEdge-Set-Fan-Speed";
            runtimeInputs = with pkgs; [ systemd ];
            text = ''
              FANSPEED="''${1:-${toString cfg.fanSpeedPercent}}"
              if ! [[ "$FANSPEED" =~ ^(100|[1-9]?[0-9])$ ]]; then
                echo "Fan speed must be a whole number between 0 and 100" >&2
                exit 1
              fi
              run0 ${lib.getExe applyFanSpeedAsRoot} "$FANSPEED"
            '';
          })}";
        };
      };
    };
}
