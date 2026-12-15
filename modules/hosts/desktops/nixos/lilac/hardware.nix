{ inputs, ... }: {
  flake.modules.nixos.lilac = {
    pkgs,
    modulesPath,
    config,
    lib,
    ...
  }: {
    imports = [
      (modulesPath + "/installer/scan/not-detected.nix")
      inputs.nixos-hardware.nixosModules.framework-intel-core-ultra-series3
    ];

    boot.initrd.availableKernelModules = [
      "nvme"
      "vmd"
      "xhci_pci"
      "thunderbolt"
      "usbhid"
      "usb_storage"
      "sd_mod"
    ];
    boot.initrd.kernelModules = [ "xe" ];
    boot.kernelModules = [ "kvm-intel" ];

    hardware.intelgpu.driver = "xe";

    hardware.graphics = {
      enable = true;
      enable32Bit = true;

      extraPackages = with pkgs; [
        intel-media-driver
        vpl-gpu-rt
      ];
    };
    environment.sessionVariables = {
      LIBVA_DRIVER_NAME = "iHD"; # Prefer the modern iHD backend
    };

    services.thermald.enable = true;
    services.power-profiles-daemon.enable = true;
    services.tlp.enable = false;
    services.intel-lpmd = {
      enable = true;
      configOverrides = {
        Mode = 0;
        PerformanceDef = -1;
        BalancedDef = 0;
        PowersaverDef = 0;
      };
    };

    # Enables DHCP on each ethernet and wireless interface. In case of scripted networking
    # (the default) this is the recommended approach. When using systemd-networkd it's
    # still possible to use this option, but it's recommended to use it in conjunction
    # with explicit per-interface declarations with `networking.interfaces.<interface>.useDHCP`.
    networking.useDHCP = lib.mkDefault true;
    # networking.interfaces.wlp192s0.useDHCP = lib.mkDefault true;

    nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
    hardware.cpu.intel.npu.enable = true;
    hardware.cpu.intel.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
    hardware.enableRedistributableFirmware = true;
    hardware.firmware = [ pkgs.sof-firmware ];

    environment.systemPackages = with pkgs.unstable; [
      linuxPackages_latest.turbostat
      linuxPackages_latest.cpupower
      intel-gpu-tools
    ];
    services.fwupd.enable = true;
    hardware.framework.enableKmod = true;
    services.fprintd.enable = true;
    services.xserver.videoDrivers = [ "modesetting" ];
    hardware.i2c.enable = true;
    boot.loader.systemd-boot.memtest86.enable = true;
    boot.loader.grub.memtest86.enable = true;
    hardware.bluetooth.enable = true; # librepods (AirPods Max)
    hardware.logitech.wireless.enable = true;
    programs.solaar = {
      enable = true;
      userService.enable = true;
    };
    hardware.keyboard.qmk.enable = true;
    services.geoclue2 = {
      enable = true;
      submitData = true;
      submissionNick = "puppyleah";
    };
    services.hardware.bolt.enable = true;
  };
}
