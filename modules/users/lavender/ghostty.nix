{inputs, ...}: let
  username = "lavender";
in {
  flake.modules.homeManager."${username}" = {pkgs, ...}: {
    programs.ghostty = {
      enable = true;
      settings = {
        background-opacity = 0.65;
      };
    };
  };

  flake.modules.homeManager."${username}-linux" = {
    programs.ghostty.settings.theme = "noctalia";
  };

  flake.modules.homeManager."${username}-darwin" = {
    programs.ghostty.package = null;
  };
}