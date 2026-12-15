{ inputs, ... }: {
  flake.modules.homeManager.lavender-desktop-linux =
    {
      lib,
      pkgs,
      ...
    }:
    {
      imports = [
        inputs.noctalia.homeModules.default
      ];

      home.packages = [ pkgs.noctalia-config-sync ];

      programs.noctalia.enable = true;
      programs.noctalia.extraPackages = [ pkgs.python314 ];
      programs.noctalia.checkConfig = true;
      programs.noctalia.settings = lib.recursiveUpdate (import ./_noctalia-config.nix) {
        shell.avatar_path = ./pfp.jpg;
        wallpaper.default.path = ./nas-flag-wallpaper.png;
      };
    };
}
