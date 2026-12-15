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

      environment.systemPackages = with pkgs; [ steamvr-linux-fixes ];

      networking.networkmanager.wifi.powersave = lib.mkForce false;

      systemd.user.services.wivrn.wantedBy = [ "graphical-session.target" ];
    };
}
