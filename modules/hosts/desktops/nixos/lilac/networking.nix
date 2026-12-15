{ ... }: {
  flake.modules.nixos.lilac = { pkgs, ... }: {
    networking.networkmanager.enable = true;
    networking.networkmanager.wifi.backend = "wpa_supplicant";
    networking.networkmanager.wifi.powersave = true;
    users.users.lavender.extraGroups = [ "networkmanager" ];
    services.tailscale = {
      enable = true;
      package = pkgs.unstable.tailscale;
      extraSetFlags = [ "--operator=lavender" ];
    };
    environment.systemPackages = [ pkgs.nextdns ];
    networking.nameservers = [
      "100.100.100.100"
      "1.1.1.1"
    ];
    networking.search = [ "risk-sidemirror.ts.net" ];
    networking.firewall.enable = false;
    services.nextdns = {
      enable = true;
      arguments = [
        "-config"
        "3a5b4a"
        "-cache-size"
        "10MB"
      ];
    };
  };
}
