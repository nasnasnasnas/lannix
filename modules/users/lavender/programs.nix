{ inputs, ... }: {
  flake.modules.nixos.lavender-desktop = { config, pkgs, ... }: {
    home-manager.users.lavender.imports = with inputs.self.modules.homeManager; [
      lavender-tools-linux
      lavender-desktop-linux
    ];
    fonts.enableDefaultPackages = true;
    fonts.packages = with pkgs; [
      noto-fonts
      noto-fonts-cjk-sans
      noto-fonts-color-emoji
      liberation_ttf
      nerd-fonts.jetbrains-mono
    ];
    # Install firefox.
    programs.firefox.enable = true;
    programs._1password.enable = true;
    programs._1password-gui.enable = true;
    programs._1password-gui.polkitPolicyOwners = [ "lavender" ];
    # 1Password requires its IPC peer group GID to be > 1000.
    users.groups.onepassword-mcp.gid = 31003;
    security.wrappers."1password-mcp" = {
      source = "${config.programs._1password-gui.package}/share/1password/1password-mcp";
      owner = "root";
      group = "onepassword-mcp";
      setuid = false;
      setgid = true;
    };
    programs.steam.enable = true;
    programs.steam.package = pkgs.steam.override {
      extraPkgs =
        pkgs': with pkgs'; [
          libxcursor
          libxi
          libxinerama
          libxscrnsaver
          libpng
          libpulseaudio
          libvorbis
          stdenv.cc.cc.lib # Provides libstdc++.so.6
          libkrb5
          keyutils
          # Add other libraries as needed
        ];
    };
    programs.kdeconnect.enable = true;
    programs.localsend.enable = true;

    environment.etc = {
      "1password/custom_allowed_browsers" = {
        text = ''
          zen-beta
          zen
          vivaldi
        '';
        mode = "0755";
      };
    };

    # Allow unfree packages
    nixpkgs.config.allowUnfree = true;

    environment.systemPackages = with pkgs; [
      powertop
      xwayland-satellite
    ];

    programs.zsh.enable = true;

    programs.alvr.enable = true;

    programs.niri.enable = true;

    programs.gamescope = {
      enable = true;
      capSysNice = false;
    };
    programs.steam.gamescopeSession.enable = true;

    services.ananicy = {
      enable = true;
      package = pkgs.ananicy-cpp;
      rulesProvider = pkgs.ananicy-cpp;
      extraRules = [
        {
          "name" = "gamescope";
          "nice" = -20;
        }
      ];
    };

    programs.librepods.enable = true;
    users.users.lavender.extraGroups = [ "librepods" ];
  };
  flake.modules.homeManager.lavender-desktop-linux = { pkgs, ... }: {
    home.packages = with pkgs; [
      unstable.vscode-fhs
      alacritty
      unstable.element-desktop
      unstable.nheko
      microsoft-edge
      prismlauncher
      lunar-client
      epiphany
      inputs.zen-browser.packages.${pkgs.stdenv.hostPlatform.system}.default
      unstable.kdePackages.kamoso
      cheese
      wl-clipboard
      libreoffice
      onlyoffice-desktopeditors
      github-desktop
      fuzzel
      waybar
      swayidle
      xeyes
      gimp3
      android-studio
      brightnessctl
      kdePackages.ark
      kdePackages.gwenview
      kdePackages.okular
      kdePackages.kate
      kdePackages.ktexteditor
      kdePackages.dolphin
      kdePackages.dolphin-plugins
      nautilus
      unstable.protonup-qt
      unstable.protontricks
      libnotify
      gpu-screen-recorder
      whitesur-icon-theme
      bottles
      unstable.jetbrains.webstorm
      unstable.jetbrains.idea
      unstable.jetbrains.rust-rover
      unstable.jetbrains.phpstorm
      unstable.jetbrains.goland
      unstable.antigravity-ide-fhs
      unstable.antigravity-hub
      unstable.antigravity-cli
      unstable.lite-xl
      zotero
      inputs.self.packages.${pkgs.stdenv.hostPlatform.system}.radaromega
      (unstable.vivaldi.override {
        enableWidevine = true;
        proprietaryCodecs = true;
        inherit widevine-cdm vivaldi-ffmpeg-codecs;
      })
      unstable.obsidian
      inputs.cider.packages.${pkgs.stdenv.hostPlatform.system}.cider
      freecad
      unstable.signal-desktop
      inputs.self.packages.${pkgs.stdenv.hostPlatform.system}.sable
    ];
  };
}
