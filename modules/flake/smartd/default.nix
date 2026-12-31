{ config, ... }:
{
  flake.modules.nixos.smartd =
    {
      lib,
      config,
      pkgs,
      ...
    }:
    let
      cfg = config.services.smartd;

      ntfySend = pkgs.writeShellApplication {
        name = "ntfy-send";
        runtimeInputs = with pkgs; [ curl ];
        text = ''
            curl -d "$SMARTD_DEVICESTRING

            $SMARTD_MESSAGE" -H "X-Priority: ${lib.toString cfg.notifications.ntfy.priority}" -H "Title:${cfg.notifications.ntfy.title}" ${cfg.notifications.ntfy.ntfyUrl}
        '';
      };
    in
    {
      options.services.smartd.notifications.ntfy = {
        enable = lib.mkEnableOption "Smartd ntfy notifications";
        ntfyUrl = lib.mkOption {
          example = "https://ntfy.sh/storage";
          description = "Ntfy endpoint to send notifications to.";
          type = lib.types.str;
        };
        priority = lib.mkOption {
          default = 3;
          example = 4;
          type = lib.types.ints.between 1 5;
        };
        title = lib.mkOption {
          default = "Storage on ${config.networking.fqdnOrHostName}";
          description = "Title for the ntfy notification.";
          type = lib.types.str;
        };
      };

      config = lib.mkIf (cfg.notifications.ntfy.enable) {
        services.smartd.defaults.monitored = lib.mkDefault ("-M exec ${lib.getExe ntfySend} " + lib.optionalString cfg.notifications.test "-M test " + "-a -o on -s (S/../.././02|L/../../7/04)");
      };
    };
}
