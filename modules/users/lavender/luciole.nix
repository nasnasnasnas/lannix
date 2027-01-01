{inputs, ...}:
let
  username = "lavender";
in
{
  flake.modules.nixos."${username}" = {pkgs, ...}: {
    services.gvfs.enable = true;
    environment.pathsToLink = [
      "/share/xdg-desktop-portal"
      "/share/applications"
    ];

    xdg.portal = {
      enable = true;
      # Home Manager's discovery path must retain the host's other backends.
      extraPortals = [
        inputs.pollen.packages.${pkgs.stdenv.hostPlatform.system}.luciole
      ];
      config = {
        common."org.freedesktop.impl.portal.FileChooser" = [
          "luciole"
          "gtk"
        ];
        niri."org.freedesktop.impl.portal.FileChooser" = [
          "luciole"
          "gtk"
        ];
      };
    };
  };

  flake.modules.homeManager."${username}-linux" =
    { pkgs, osConfig, ... }:
    let
      luciole = inputs.pollen.packages.${pkgs.stdenv.hostPlatform.system}.luciole;
    in
    {
      xdg.portal = {
        enable = true;
        # Home Manager's discovery path must retain the host's other backends.
        extraPortals = [luciole] ++ osConfig.xdg.portal.extraPortals;
        configPackages = osConfig.xdg.portal.configPackages;
        config = {
          common."org.freedesktop.impl.portal.FileChooser" = [
            "luciole"
            "gtk"
          ];
          niri."org.freedesktop.impl.portal.FileChooser" = [
            "luciole"
            "gtk"
          ];
        };
      };

      xdg.configFile."luciole/config.toml".source =
        (pkgs.formats.toml {}).generate "luciole-config.toml" {
          browser = {
            view_mode = "grid";
            show_hidden = false;
          };
        };
    };
}
