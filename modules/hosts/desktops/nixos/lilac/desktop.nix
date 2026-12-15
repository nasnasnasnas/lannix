{inputs, ...}: {
  flake.modules.nixos.lilac = {pkgs, ...}: {
    imports = [
      inputs.noctalia-greeter.nixosModules.default
    ];

    # COSMIC used to switch these on too. All of them are still consumed by
    # Umbriel/Noctalia, so make them explicit instead of a side effect of a
    # desktop environment we no longer run.
    services.upower.enable = true; # Noctalia battery widget
    services.geoclue2 = {
      enable = true; # submitData below is inert without it
      submitData = true;
      submissionNick = "puppyleah";
    };
    services.avahi.enable = true; # CUPS mDNS printer discovery
    xdg.sounds.enable = true; # Noctalia notification sounds
    services.orca.enable = true; # Super+Alt+S bind; also pulls at-spi2-core
    # QT_QPA_PLATFORMTHEME below names qt5ct; without this the plugin is absent.
    qt = {
      enable = true;
      platformTheme = "qt5ct";
    };
    # COSMIC supplied the "Cosmic" fallback cursor theme; use the GTK default.
    xdg.icons.fallbackCursorThemes = ["Adwaita"];

    services.fprintd.enable = true;

    # Configure keymap in X11
    services.xserver.videoDrivers = ["modesetting"];
    services.xserver.xkb = {
      layout = "us";
      variant = "";
    };

    # Enable CUPS to print documents.
    services.printing.enable = true;

    # Enable sound with pipewire.
    services.pulseaudio.enable = false;
    security.rtkit.enable = true;
    services.pipewire = {
      enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      pulse.enable = true;
      # If you want to use JACK applications, uncomment this
      #jack.enable = true;
    };

    services.xserver.enable = true;
    services.xserver.xkb.options = "terminate:";
    services.displayManager.sddm = {
      theme = "catppuccin-mocha-lavender"; # -lavender";
      enable = false;
      enableHidpi = true;
      wayland.enable = true;
    };
    # services.displayManager.cosmic-greeter.enable = true;
    services.displayManager.noctalia-greeter = {
      enable = true;
      package = inputs.noctalia-greeter.packages.${pkgs.stdenv.hostPlatform.system}.default;
      passwordless-sync-users = ["lavender"];

      # Optional configuration
      greeter-args = "--session Umbriel";
    };

    # use gnome keyring
    services.gnome.gnome-keyring.enable = true;
    security.pam.services = {
      # nixpkgs 26.11 builds /etc/pam.d/greetd as `auth substack login`, so the
      # greetd service has no auth rules of its own and its fprintAuth option is
      # inert. login takes fprintAuth from services.fprintd.enablePam (true), so
      # pam_fprintd sits `sufficient` ahead of pam_unix: greetd waits on the
      # reader instead of taking the typed password, and pam_gnome_keyring never
      # gets it, leaving the login keyring locked. Same workaround nixpkgs uses
      # for GDM. swaylock keeps fingerprint auth.
      login.fprintAuth = false;
      login.enableGnomeKeyring = true;
      sddm.enableGnomeKeyring = true;
    };
    security.pam.services.swaylock = {};
    programs.seahorse.enable = true;
    security.polkit.enable = true;

    programs.solaar = {
      enable = true;
      userService.enable = true;
    };

    environment.sessionVariables = {
      NIXOS_OZONE_WL = "1";
      QT_QPA_PLATFORM = "wayland;xcb";
      QT_QPA_PLATFORMTHEME = "qt5ct";
      QT_STYLE_OVERRIDE = "Fusion";
      QS_ICON_THEME = "WhiteSur-dark";
    };
  };
}
