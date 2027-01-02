{ inputs, ... }: {
  flake.modules.nixos.Savannah =
    {
      pkgs,
      lib,
      ...
    }:
    {
      # imports = with inputs.self.modules.nixos; [
      #   system-cli
      #   systemd-boot
      #   impermanence
      # ];

      # imports = [
      #   #inputs.arion.nixosModules.arion
      # ];

      imports = with inputs.self.modules.nixos; [
        dell-poweredge
      ];
      
      services.dell-poweredge.fan-control = {
        enable = true;
        maxFanSpeed = 45;
        minFanSpeed = 16;
        fanSpeedIncrement = 1;
        refreshInterval = 1;
      };

      server-observability = {
        enable = true;
        extraPrometheusScrapeTargets = {
          # synapse = [ "127.0.0.1:19000/_synapse/metrics" ];
        };
      };

      environment.systemPackages = with pkgs; [
        git
        wget
        curl
        btop
        fastfetch
        hyfetch
        nixd
        ripgrep
        bun
        htop
        dua
      ];

      boot.loader.systemd-boot.enable = true;
      boot.loader.efi.canTouchEfiVariables = true;

      nix.settings.trusted-users = [ "lavender" ];

      programs.nix-ld = {
        enable = true;
      };

      systemd.oomd.enable = true;
      boot.zswap = {
        enable = true;
        compressor = "zstd";
        maxPoolPercent = 20;
      };

      nixpkgs.overlays = [ inputs.nix-cachyos-kernel.overlays.default ];
      boot.kernelPackages = pkgs.cachyosKernels."linuxPackages-cachyos-latest-lto-x86_64-v3";

      # nix.settings.substituters = [ "https://attic.xuyh0120.win/lantian" ];
      # nix.settings.trusted-public-keys = [ "lantian:EeAUQ+W+6r7EtwnmYjeVwx5kOGEBpjlBfPlzGlTNvHc=" ];

      # Set your time zone.
      time.timeZone = "America/Indiana/Indianapolis";

      # modules.fd.enable = true; # Enable fd file search

      users.users."lavender" = {
        isNormalUser = true;
        description = "Lavender";
        extraGroups = [ "networkmanager" "wheel" "docker" ];
        packages = with pkgs; [];
        openssh.authorizedKeys.keys = [
            "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIF5TLqC2CVL78/Clc5Rc4FKQGJP1FbUKpV7N1kU/+WIw"
            "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIIQE1xp7my+LZ+ReTDg1kf/orVLCB7cOBPfsdRnqin1u"
        ];
      };

      users.users.root.openssh.authorizedKeys.keys = [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIM+9gEtoUZS0D6LAu7Jz8WnIRrKNna2zfH6F7QxzaeZa"
      ];

      services.openssh.enable = true;
      # Leave IPv6 :22 to Forgejo (published by its container); host sshd stays on
      # IPv4 :22 for LAN/Tailscale admin and deploys.
      services.openssh.listenAddresses = [
        {
          addr = "0.0.0.0";
          port = 22;
        }
      ];
      services.openssh.settings = {
        PasswordAuthentication = false;
        KbdInteractiveAuthentication = false;
        PermitRootLogin = "prohibit-password";
      };

      nix.gc = {
        automatic = true;
        dates = "weekly";
        options = "--delete-older-than 7d";
      };

      # Tailscale
      networking.firewall.checkReversePath = "loose";

      # LiveKit / Matrix-RTC media + TURNS (TURNS 5349 is published by caddy's layer4 listener,
      # 7881 + the 50100-50200/udp range are published directly by the livekit container).
#       networking.firewall.allowedTCPPorts = [
#         7881
#         5349
#       ];
      networking.firewall.allowedUDPPorts = [ 443 ]; # HTTP/3
#       networking.firewall.allowedUDPPortRanges = [
#         {
#           from = 50100;
#           to = 50200;
#         }
#       ];

      services.resolved.enable = true;
      services.tailscale = {
        enable = true;
        useRoutingFeatures = "server";
      };

      services.tlp.enable = false;
#       hardware.graphics.enable = true;
      hardware.enableRedistributableFirmware = true;

      # This value determines the NixOS release from which the default
      # settings for stateful data, like file locations and database versions
      # on your system were taken. It‘s perfectly fine and recommended to leave
      # this value at the release version of the first install of this system.
      # Before changing this value read the documentation for this option
      # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
      system.stateVersion = "26.11"; # Did you read the comment?
    };
}
