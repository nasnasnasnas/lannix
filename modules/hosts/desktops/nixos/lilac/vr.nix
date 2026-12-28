{
  flake.modules.nixos.lilac =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      services.wivrn = {
        enable = true;
        openFirewall = false;
        steam.importOXRRuntimes = true;
        steam.package = config.programs.steam.package;
        highPriority = true;
      };

      services.wivrn.config = {
        enable = true;
        json.encoder = {
          encoder = "vaapi";
          codec = "h265";
        };
      };

      programs.alvr.enable = true;

      # ALVR's pinned ffmpeg 6.0 predates svt-av1 4.0's renamed aq_mode field.
      nixpkgs.overlays = [
        (_final: prev: {
          alvr = prev.alvr.override {
            ffmpeg-alvr = prev.alvr.passthru.ffmpeg-alvr.overrideAttrs (old: {
              patches = old.patches ++ [ ./ffmpeg-svtav1-aq-mode.patch ];
            });
          };
        })
      ];

      environment.systemPackages = with pkgs; [ steamvr-linux-fixes ];

      networking.networkmanager.wifi.powersave = lib.mkForce false;

      systemd.user.services.wivrn.wantedBy = [ "graphical-session.target" ];
    };
}
