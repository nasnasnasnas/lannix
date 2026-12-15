{inputs, ...}: {
  flake.modules.nixos.nea-desktop = {pkgs, ...}: {
    imports = [inputs.noctalia-greeter.nixosModules.default];

    services.displayManager.noctalia-greeter = {
      enable = true;
      passwordless-sync-users = ["nea"];
      # Appearance is supplied by Noctalia's sync.toml so subsequent palette,
      # wallpaper, font, and monitor changes follow the desktop automatically.
      settings = {
        session.default = "niri";
        user.default = "nea";
        clock.time_format = "{:%I:%M %p}";
        keyboard = {
          layout = "us";
          numlock = true;
        };
        cursor = {
          theme = "breeze_cursors";
          size = 24;
          path = pkgs.kdePackages.breeze;
        };
      };
    };

    # /etc/pam.d/greetd is `auth substack login` on nixpkgs 26.11, so greetd
    # inherits login's auth stack and fprintAuth on the greetd service is
    # inert. login defaults to fprintAuth = services.fprintd.enablePam, and
    # pam_fprintd sits ahead of pam_unix: the greeter blocks on a fingerprint
    # and pam_gnome_keyring never gets the password, so the keyring stays
    # locked. See nixpkgs's GDM module for the same workaround.
    security.pam.services.login = {
      enableGnomeKeyring = true;
      fprintAuth = false;
    };
  };
}
