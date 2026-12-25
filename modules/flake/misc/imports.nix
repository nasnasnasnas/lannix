{ inputs, ... }: {
  flake-file.inputs = {
    _1password-shell-plugins = {
      url = "github:1Password/shell-plugins";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    arion = {
      url = "github:hercules-ci/arion";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake";
      # IMPORTANT: we're using "libgbm" and is only available in unstable so ensure
      # to have it up-to-date or simply don't specify the nixpkgs input
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-flatpak.url = "github:gmodena/nix-flatpak/?ref=latest";

    nixos-hardware.url = "github:NixOS/nixos-hardware/master";

    noctalia = {
      url = "github:noctalia-dev/noctalia";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    noctalia-greeter = {
      url = "github:noctalia-dev/noctalia-greeter";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    # Keep Umbriel's own nixpkgs lock so upstream's binary cache can match.
    umbriel.url = "github:noctalia-dev/umbriel";

    winapps = {
      url = "github:winapps-org/winapps";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    nix-cachyos-kernel.url = "github:xddxdd/nix-cachyos-kernel/release";

    lazyvim.url = "github:pfassina/lazyvim-nix/v16.0.1"; # TODO: Go back to main once #117 is resolved

    llm-agents.url = "github:numtide/llm-agents.nix";
    omp.url = "github:can1357/oh-my-pi";

    fenix = {
      url = "github:nix-community/fenix";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    helium = {
      url = "github:tomsch/helium-nix";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    tern = {
      url = "github:stencil-hq/tern/v1.0.0";
      flake = false;
    };

    bun2nix.url = "github:nix-community/bun2nix";
    bun2nix.inputs.nixpkgs.follows = "nixpkgs";

    bootvine = {
      url = "git+https://codeberg.org/wvhulle/bootvine";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    hex = {
      # Stable release; the default `dev` branch is untested on Linux.
      url = "github:anomalyco/hex/v3.2.0";
      # Needs rustc >= 1.97 (26.05 ships 1.95). Hex's glibc must not be older
      # than the system graphics drivers' or it finds no Vulkan adapter;
      # unstable's 2.44 is newer than 26.05's 2.42.
      inputs.nixpkgs.follows = "nixpkgs-unstable";
      inputs.home-manager.follows = "home-manager-unstable";
    };

    nirinit = {
      url = "github:amaanq/nirinit";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    cider.url = "github:dmnc98/cider-flake";
    cider.inputs.nixpkgs.follows = "nixpkgs";

    spicetify-nix = {
      url = "github:Gerg-L/spicetify-nix";
      # master tracks nixos-unstable.
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    # Use the archive to avoid Lix 2.94's Git fetcher failing on packed refs.
    # Pin to the release tag; main tracks unreleased changes (and has shipped a
    # broken cargoDeps hash before).
    sable = {
      url = "https://git.sable.moe/SableClient/sable-next/archive/v26.12.3.tar.gz";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    disko.url = "github:nix-community/disko/latest";
    disko.inputs.nixpkgs.follows = "nixpkgs";
  };

  # imports = [
  #   inputs.arion.flakeModules.arion
  #   inputs.zen-browser.flakeModules.zen-browser
  #   inputs["nix-flatpak"].flakeModules.nix-flatpak
  #   inputs.noctalia.flakeModules.noctalia-shell
  #   inputs.winapps.flakeModules.winapps
  #   inputs["nix-cachyos-kernel"].flakeModules.nix-cachyos-kernel
  #   inputs.nixos-hardware.flakeModules.nixos-hardware
  # ];
}
