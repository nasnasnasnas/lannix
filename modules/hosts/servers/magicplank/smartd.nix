{ inputs, ... }: {
  flake.modules.nixos.magicplank =
    {
      pkgs,
      lib,
      ...
    }:
    {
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
