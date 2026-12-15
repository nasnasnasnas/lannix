{ ... }: {
  flake.modules.homeManager.lavender-desktop = {
    programs.ghostty = {
      enable = true;
      settings = {
        background-opacity = 0.65;
      };
    };
  };

  flake.modules.homeManager.lavender-desktop-linux = {
    programs.ghostty.settings.theme = "noctalia";
  };

  flake.modules.homeManager.lavender-desktop-darwin = { pkgs, ... }: {
    programs.ghostty.package = pkgs.ghostty-bin;
  };
}
