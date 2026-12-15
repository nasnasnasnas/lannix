{ inputs, ... }: {
  flake.modules.homeManager.lavender = { pkgs, lib, ... }: {
    imports = with inputs.self.modules.homeManager; [
      default-settings
      lavender-shell
      lavender-editor
      lavender-fetch
      lavender-nix-shells
    ];
    home.username = lib.mkDefault "lavender";
    home.packages = [ pkgs.htop ];
    programs.fish.enable = true;
    programs.direnv = {
      enable = true;
      enableFishIntegration = true;
    };
    programs.eza = {
      enable = true;
      enableFishIntegration = true;
      icons = "auto";
    };
    programs.git = {
      enable = true;
      settings.user = {
        name = "lavender.sys";
        email = "catgirl@catgirlin.space";
      };
    };
  };
}
