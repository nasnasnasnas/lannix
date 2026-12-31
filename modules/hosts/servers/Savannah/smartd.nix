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
        smartd
      ];

      services.smartd = {
        enable = true;
        notifications.test = true;
        notifications.ntfy = {
          enable = true;
          ntfyUrl = "https://ntfy.szpunar.cloud/storage";
        };
      };
    };
}
