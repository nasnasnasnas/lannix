{inputs, ...}: let
  username = "lavender";
in {
  flake.modules.nixos."${username}" = {pkgs, ...}: let
    agents = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};
  in {
    # Allow unfree packages
    nixpkgs.config.allowUnfree = true;

    # List packages installed in system profile. To search, run:
    # $ nix search wget
    environment.systemPackages = with pkgs; [
      #  vim # Do not forget to add an editor to edit configuration.nix! The Nano editor is also installed by default.
      wget
      git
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
      unstable.antigravity-cli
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
  };
}
