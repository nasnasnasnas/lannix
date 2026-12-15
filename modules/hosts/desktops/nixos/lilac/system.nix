{...}: {
  flake.modules.nixos.lilac = {
    systemd.oomd.enable = true;

    security.sudo.enable = false;
    security.run0 = {
      enable = true;
      sudo-shim.enable = true;
    };

    # Tern installs its ABKit WPE WebKit engine under ~/.local/share/tern/abkit,
    # outside any Nix store path, so its ABHost/ABWebProcess helpers keep the
    # generic /lib64 interpreter and need libstdc++ from the host. Without nix-ld
    # the stub interpreter refuses them and every page's web process dies.
    programs.nix-ld.enable = true;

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

    services.logind.settings.Login.HandlePowerKey = "suspend";

    nix.gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 30d";
    };

    nix.optimise.automatic = true;
    nix.optimise.dates = ["03:30"];

    virtualisation.docker.enable = true;
  };
}
