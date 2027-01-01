{inputs, ...}: {
  flake.modules.nixos.lilac = {
    pkgs,
    lib,
    ...
  }: let
    packages = inputs.pollen.packages.${pkgs.stdenv.hostPlatform.system};
    # Pollen's default package only provides the lock screen. Include the
    # native login manager for the greeter account and systemd service.
    pollenGreeter = packages.pollen-greeter.overrideAttrs (old: {
      mesonFlags =
        old.mesonFlags
        ++ [
          "-Dgreeter_init=custom"
          "-Dgreeter_user=greeter"
          "-Dgreeter_umbriel=${packages.umbriel}/bin/umbriel"
        ];
    });
  in {
    programs.umbriel = {
      enable = true;
      package = packages.umbriel;
      portalPackage = packages.xdg-desktop-portal-umbriel;
    };

    programs.gnupg.agent = {
      enable = true;
      pinentryPackage = packages.pinentry-pollen;
    };

    environment.systemPackages = [
      packages.pollen-session
      packages.pollen-desktop
      packages.pollen-settings
      pollenGreeter
      packages.luciole
      packages.pollen-calc
    ];

    services.displayManager.sessionPackages = [packages.pollen-session];
    systemd.packages = [packages.pollen-session];

    environment.pathsToLink = [
      # Pollen Greeter discovers sessions from the system profile.
      "/share/wayland-sessions"
    ];

    xdg.portal = {
      configPackages = [packages.pollen-session];
      extraPortals = [packages.pollen-desktop];
    };

    services.gvfs.enable = true;
    services.udisks2.enable = true;

    # Pollen's login manager expects a dedicated unprivileged account with a
    # private home for its session history.
    users.groups.greeter = {};
    users.users.greeter = {
      isSystemUser = true;
      group = "greeter";
      home = "/var/lib/greeter";
      createHome = true;
      homeMode = "0700";
      description = "Pollen login screen";
    };

    # Pollen login authenticates through dedicated PAM services. Keep the
    # keyring unlock and the greetd fingerprint workaround from configuration.nix.
    security.pam.services = {
      "pollen-login" = {
        unixAuth = true;
        startSession = true;
        enableGnomeKeyring = true;
      };
      "pollen-login-greeter" = {
        unixAuth = true;
        startSession = true;
      };
    };

    # Pollen's login appearance service is D-Bus activated and uses Polkit.
    services.dbus.packages = [pollenGreeter];

    # Greeter configuration is copied so the login manager's no-symlink policy
    # accepts the regular root-owned file.
    environment.etc."pollen-greeter/config.toml" = {
      mode = "0644";
      text = ''
        [session]
        default = "pollen"
      '';
    };

    systemd.services = {
      "pollen-login" = {
        description = "Pollen login screen";
        aliases = ["display-manager.service"];
        wantedBy = ["graphical.target"];
        restartIfChanged = false;
        unitConfig = {
          After = [
            "systemd-user-sessions.service"
            "plymouth-quit-wait.service"
            "getty@tty1.service"
            "kmsconvt@tty1.service"
          ];
          Wants = ["systemd-user-sessions.service"];
          Conflicts = [
            "getty@tty1.service"
            "kmsconvt@tty1.service"
          ];
          StartLimitIntervalSec = 30;
          StartLimitBurst = 5;
        };
        serviceConfig = {
          Type = "simple";
          ExecStart = "${pollenGreeter}/bin/pollen-login";
          KillMode = "mixed";
          TimeoutStopSec = 15;
          Restart = "always";
          RestartSec = 1;
        };
      };

      # The Pollen login unit reserves tty1; don't let NixOS activate getty there.
      "autovt@tty1".enable = false;
    };

    systemd.defaultUnit = lib.mkDefault "graphical.target";
  };
}
