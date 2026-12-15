{inputs, ...}: {
  flake.modules.nixos.lilac = {pkgs, ...}: {
    imports = [
      inputs.bootvine.nixosModules.default
    ];

    boot.zswap = {
      enable = true;
      compressor = "zstd";
      maxPoolPercent = 20;
    };

    boot.loader.systemd-boot.enable = true;
    boot.loader.systemd-boot.configurationLimit = 5;
    boot.loader.efi.canTouchEfiVariables = true;
    boot.loader.systemd-boot.memtest86.enable = true;
    boot.loader.grub.memtest86.enable = true;

    # boot.kernelParams = [
    #   "quiet"
    #   "splash"
    # ];

    # boot.plymouth = {
    #   enable = true;
    #   theme = "bgrt";
    # };

    services.bootvine.enable = true;

    nixpkgs.overlays = [inputs.nix-cachyos-kernel.overlays.default];
    boot.kernelPackages = pkgs.cachyosKernels."linuxPackages-cachyos-latest-lto-x86_64-v3";
  };
}
