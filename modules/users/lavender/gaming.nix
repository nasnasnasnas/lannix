{...}: let
  username = "lavender";
in {
  flake.modules.nixos."${username}" = {pkgs, ...}: {
    programs.steam.enable = true;
    programs.steam.package = pkgs.steam.override {
      extraPkgs = pkgs':
        with pkgs'; [
          libxcursor
          libxi
          libxinerama
          libxscrnsaver
          libpng
          libpulseaudio
          libvorbis
          stdenv.cc.cc.lib # Provides libstdc++.so.6
          libkrb5
          keyutils
          # Add other libraries as needed
        ];
    };

    programs.alvr.enable = true;

    programs.gamescope = {
      enable = true;
      capSysNice = false;
    };
    programs.steam.gamescopeSession.enable = true;

    services.ananicy = {
      enable = true;
      package = pkgs.ananicy-cpp;
      rulesProvider = pkgs.ananicy-cpp;
      extraRules = [
        {
          "name" = "gamescope";
          "nice" = -20;
        }
      ];
    };
  };
}
