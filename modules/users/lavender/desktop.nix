{inputs, ...}: let
  username = "lavender";
in {
  # linux-only home manager bits (1Password shell plugins, desktop integration);
  # imported by the nixos user module in configuration.nix, left out of darwin.
  flake.modules.homeManager."${username}-linux" = {pkgs, ...}: {
    imports = [inputs._1password-shell-plugins.hmModules.default];

    programs._1password-shell-plugins = {
      enable = true;
      package = null;
      plugins = [pkgs.gh];
    };

    home.packages = [
      pkgs.polyphony
      # Tern uses Zenity for close-confirmation dialogs on Linux.
      pkgs.zenity
    ];
    gtk = {
      enable = true;
      iconTheme = {
        name = "Adwaita";
        package = pkgs.adwaita-icon-theme;
      };
    };
    programs.fish.interactiveShellInit = ''
      # Tern passes WAYLAND_DISPLAY to new shells but drops NIRI_SOCKET.
      if not set -q NIRI_SOCKET
        set -l niri_socket (${pkgs.systemd}/bin/systemctl --user show-environment 2>/dev/null \
          | string replace --filter --regex '^NIRI_SOCKET=' "")
        if test -S "$niri_socket"
          set -gx NIRI_SOCKET "$niri_socket"
        end
      end
    '';
    xdg.configFile."niri/config.kdl".source = ./niri.kdl;
    home.file.".local/bin/niri-tern" = {
      source = ./niri-tern.sh;
      executable = true;
    };
  };
}
