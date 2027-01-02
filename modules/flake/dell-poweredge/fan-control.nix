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
    in
    {
      options.services.dell-poweredge.fan-control = {
        enable = lib.mkEnableOption "Dell PowerEdge Fan Control";
        desiredTemperature = lib.mkOption {
          type = lib.types.int;
          default = 65;
        };
        maxFanSpeed = lib.mkOption {
          type = lib.types.int;
          default = 40;
        };
        minFanSpeed = lib.mkOption {
          type = lib.types.int;
          default = 15;
        };
        fanSpeedIncrement = lib.mkOption {
          type = lib.types.int;
          default = 3;
        };
        desiredTemperatureTolerance = lib.mkOption {
          type = lib.types.int;
          default = 3;
        };
        warningIncrement = lib.mkOption {
          type = lib.types.int;
          default = 30;
        };
        refreshInterval = lib.mkOption {
          type = lib.types.int;
          default = 4;
        };
        criticalTemp = lib.mkOption {
          type = lib.types.int;
          default = 75;
        };
      };

      config = lib.mkIf cfg.enable {
        systemd.services.fanControl = {
          enable = true;
          description = "Runs the PowerEdge fan control script for Dell Servers.";
          environment = {
            DESIREDTEMPERATURE = toString cfg.desiredTemperature;
            MAXFANSPEED = toString cfg.maxFanSpeed;
            MINFANSPEED = toString cfg.minFanSpeed;
            FANSPEEDINCREMENT = toString cfg.fanSpeedIncrement;
            DESIREDTEMPERATURETOLERANCE = toString cfg.desiredTemperatureTolerance;
            WARNINGINCREMENT = toString cfg.warningIncrement;
            REFRESHINTERVAL = toString cfg.refreshInterval;
            CRITICALTEMP = toString cfg.criticalTemp;
          };
          serviceConfig = {
            Type = "simple";
            ExecStart =
              let
                script = pkgs.writeShellApplication {
                  name = "PowerEdge-Fan-Control";
                  runtimeInputs = with pkgs; [
                    ipmitool
                    lm_sensors
                    gawk
                    coreutils
                    inetutils
                    curl
                  ];
                  text = builtins.readFile ./fan-control/script.bash;
                };
              in
              lib.getExe script;
          };
          wantedBy = [ "multi-user.target" ];
        };
      };
    };
}
