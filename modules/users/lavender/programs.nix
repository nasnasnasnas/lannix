{
  inputs,
  self,
  ...
}:
let
  username = "lavender";
in
{
  flake.modules.nixos."${username}" =
    { config, pkgs, ... }:
    let
      agents = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};
    in
    {
      # Install firefox.
      programs.firefox.enable = true;
      programs._1password.enable = true;
      programs._1password-gui.enable = true;
      programs._1password-gui.polkitPolicyOwners = [ "lavender" ];
      # 1Password requires its IPC peer group GID to be > 1000 (matching nixpkgs' 31001/31002).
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

      # List packages installed in system profile. To search, run:
      # $ nix search wget
      environment.systemPackages = with pkgs; [
        #  vim # Do not forget to add an editor to edit configuration.nix! The Nano editor is also installed by default.
        wget
        git
        gh
        unstable.bun
        unstable.nodejs_24
        unstable.vscode-fhs
        ghostty
        alacritty
        unstable.element-desktop
        unstable.nheko
        # unstable.fluffychat
        microsoft-edge
        fastfetch
        hyfetch
        prismlauncher
        lunar-client
        powertop
        rustup
        epiphany
        seahorse
        (catppuccin-sddm.override {
          flavor = "mocha";
          accent = "lavender";
          font = "Noto Sans";
          fontSize = "13";
          background = "${./nas-flag-wallpaper.png}";
          loginBackground = true;
        })

        inputs.zen-browser.packages.${pkgs.stdenv.hostPlatform.system}.default
        unstable.kdePackages.kamoso
        cheese
        wl-clipboard
        libreoffice
        clang
        # libreoffice-collabora
        onlyoffice-desktopeditors
        rustup
        clang
        github-desktop
        gh
        fuzzel
        waybar

        nil
        nixd
        powershell
        xwayland-satellite
        # swaylock
        swayidle
        # mako
        xeyes
        gimp3
        android-studio
        brightnessctl

        # kde stuff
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
        flyctl

        inputs.noctalia.packages.${pkgs.stdenv.hostPlatform.system}.default
        gpu-screen-recorder
        whitesur-icon-theme
        easyeffects

        nextdns
        bottles
        dua
        zulu25

        agents.claude-code
        inputs.self.packages.${pkgs.stdenv.hostPlatform.system}.omp
        agents.opencode2
        agents.junie
        agents.herdr

        unstable.jetbrains.webstorm
        unstable.jetbrains.idea
        # unstable.jetbrains.rider
        unstable.jetbrains.rust-rover
        # unstable.jetbrains.clion
        unstable.jetbrains.phpstorm
        unstable.jetbrains.goland
        unstable.antigravity-ide-fhs
        unstable.antigravity-hub
        unstable.lite-xl

        btop
        unstable.typst
        unstable.tinymist
        unstable.typstyle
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

      programs.zsh.enable = true;

      programs.alvr.enable = true;

      programs.niri.enable = true;

      programs.direnv.enable = true;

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
      users.users."${username}".extraGroups = [ "librepods" ];
    };
}
