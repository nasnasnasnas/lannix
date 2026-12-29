{ inputs, ... }: {
  flake.modules.nixos.lilac = { pkgs, ... }: {
    imports = with inputs.self.modules.nixos; [
      home-manager
      lavender # (adds leah user + home manager config)
      inputs.nix-flatpak.nixosModules.nix-flatpak
      inputs.noctalia-greeter.nixosModules.default
      inputs.bootvine.nixosModules.default
    ];

    environment.systemPackages = with pkgs; [
      # Add your system packages here
      ddcutil

      # intel core ultra 3
      unstable.linuxPackages_latest.turbostat
      unstable.linuxPackages_latest.cpupower
      unstable.intel-gpu-tools

      # COSMIC used to install these. Still used here, so they are explicit now.
      playerctl # niri.kdl XF86AudioPlay/Next/Prev
      alsa-utils # alsamixer
      xdg-user-dirs # xdg-user-dirs-update, xdg-user-dir
      glib # gsettings/gio, called by Noctalia at runtime
      adwaita-icon-theme # fallback cursor theme above; greeter runs outside the user profile
    ];

    systemd.oomd.enable = true;
    boot.zswap = {
      enable = true;
      compressor = "zstd";
      maxPoolPercent = 20;
    };

    security.sudo.enable = false;
    security.run0 = {
      enable = true;
      sudo-shim.enable = true;
    };

    # COSMIC used to switch these on too. All of them are still consumed by
    # Umbriel/Noctalia, so make them explicit instead of a side effect of a
    # desktop environment we no longer run.
    services.upower.enable = true; # Noctalia battery widget
    hardware.bluetooth.enable = true; # librepods (AirPods Max)
    services.geoclue2.enable = true; # submitData below is inert without it
    services.avahi.enable = true; # CUPS mDNS printer discovery
    xdg.sounds.enable = true; # Noctalia notification sounds
    services.orca.enable = true; # Super+Alt+S bind; also pulls at-spi2-core
    # QT_QPA_PLATFORMTHEME below names qt5ct; without this the plugin is absent.
    qt = {
      enable = true;
      platformTheme = "qt5ct";
    };
    # COSMIC supplied the "Cosmic" fallback cursor theme; use the GTK default.
    xdg.icons.fallbackCursorThemes = [ "Adwaita" ];

    # Tern installs its ABKit WPE WebKit engine under ~/.local/share/tern/abkit,
    # outside any Nix store path, so its ABHost/ABWebProcess helpers keep the
    # generic /lib64 interpreter and need libstdc++ from the host. Without nix-ld
    # the stub interpreter refuses them and every page's web process dies.
    programs.nix-ld.enable = true;

    nix.settings.trusted-users = [ "lavender" ];

    users.users.root.openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIM+9gEtoUZS0D6LAu7Jz8WnIRrKNna2zfH6F7QxzaeZa"
    ];

    users.users.lavender = {
      extraGroups = [
        "networkmanager"
        "wheel"
      ];
    };

    services.openssh.enable = true;
    services.openssh.settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "prohibit-password";
    };

    services.fwupd.enable = true;
    hardware.framework.enableKmod = true;

    boot.loader.systemd-boot.enable = true;
    boot.loader.systemd-boot.configurationLimit = 10;
    boot.loader.efi.canTouchEfiVariables = true;

    services.logind.settings.Login.HandlePowerKey = "suspend";

    # boot.kernelParams = [
    #   "quiet"
    #   "splash"
    # ];

    # boot.plymouth = {
    #   enable = true;
    #   theme = "bgrt";
    # };

    services.bootvine.enable = true;

    nixpkgs.overlays = [ inputs.nix-cachyos-kernel.overlays.default ];
    boot.kernelPackages = pkgs.cachyosKernels."linuxPackages-cachyos-latest-lto-x86_64-v3";

    networking.networkmanager.enable = true;
    networking.networkmanager.wifi.backend = "wpa_supplicant";
    networking.networkmanager.wifi.powersave = true;

    # Set your time zone.
    time.timeZone = "America/Indiana/Indianapolis";

    # Select internationalisation properties.
    i18n.defaultLocale = "en_US.UTF-8";

    i18n.extraLocaleSettings = {
      LC_ADDRESS = "en_US.UTF-8";
      LC_IDENTIFICATION = "en_US.UTF-8";
      LC_MEASUREMENT = "en_US.UTF-8";
      LC_MONETARY = "en_US.UTF-8";
      LC_NAME = "en_US.UTF-8";
      LC_NUMERIC = "en_US.UTF-8";
      LC_PAPER = "en_US.UTF-8";
      LC_TELEPHONE = "en_US.UTF-8";
      LC_TIME = "en_US.UTF-8";
    };

    services.fprintd.enable = true;

    # Enable the X11 windowing system.
    # services.xserver.enable = true;
    #     services.xserver.enable = true;
    services.xserver.videoDrivers = [ "modesetting" ];

    # Configure keymap in X11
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

      # use the example session manager (no others are packaged yet so this is enabled by default,
      # no need to redefine it in your config for now)
      #media-session.enable = true;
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
      passwordless-sync-users = [ "lavender" ];

      # Optional configuration
      greeter-args = "--session Umbriel";
    };
    hardware.i2c.enable = true;
    boot.loader.systemd-boot.memtest86.enable = true;
    boot.loader.grub.memtest86.enable = true;

    services.tailscale = {
      enable = true;
      package = pkgs.unstable.tailscale;
      extraSetFlags = [
        "--operator=lavender"
      ];
    };
    networking.nameservers = [
      "100.100.100.100"
      "1.1.1.1"
    ];
    networking.search = [ "risk-sidemirror.ts.net" ];

    systemd.user.services.tailscale-systray = {
      enable = true;
      after = [ "tailscaled.service" ];
      wantedBy = [ "default.target" ];
      description = "Tailscale Systray";
      serviceConfig = {
        Type = "simple";
        ExecStart = "${pkgs.unstable.tailscale}/bin/tailscale systray";
      };
    };

    nix.gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 30d";
    };

    nix.optimise.automatic = true;
    nix.optimise.dates = [ "03:30" ];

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
    security.pam.services.swaylock = { };
    programs.seahorse.enable = true;
    security.polkit.enable = true;

    # services.cpupower-gui.enable = true;

    hardware.logitech.wireless = {
      enable = true;
    };
    programs.solaar = {
      enable = true;
      userService.enable = true;
    };
    hardware.keyboard.qmk.enable = true;

    services.geoclue2 = {
      submitData = true;
      submissionNick = "puppyleah";
    };

    environment.sessionVariables = {
      NIXOS_OZONE_WL = "1";
      QT_QPA_PLATFORM = "wayland;xcb";
      QT_QPA_PLATFORMTHEME = "qt5ct";
      QT_STYLE_OVERRIDE = "Fusion";
      QS_ICON_THEME = "WhiteSur-dark";
    };

    services.flatpak.enable = true;
    services.flatpak.packages = [
      "org.vinegarhq.Sober"
      "org.vinegarhq.Vinegar"
    ];

    services.hardware.bolt.enable = true;

    networking.firewall.enable = false;

    virtualisation.docker.enable = true;

    services.nextdns = {
      enable = true;
      arguments = [
        "-config"
        "3a5b4a"
        "-cache-size"
        "10MB"
      ];
    };

    # This value determines the NixOS release from which the default
    # settings for stateful data, like file locations and database versions
    # on your system were taken. It‘s perfectly fine and recommended to leave
    # this value at the release version of the first install of this system.
    # Before changing this value read the documentation for this option
    # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
    system.stateVersion = "25.05"; # Did you read the comment?
  };
}
