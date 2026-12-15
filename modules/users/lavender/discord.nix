{ inputs, ... }: {
  flake.modules.nixos.lavender-desktop.imports = [ inputs.self.modules.nixos.discord-phoenix ];
  flake.modules.homeManager.lavender-desktop-linux = { pkgs, ... }: {
    home.packages = with pkgs; [
      unstable.vesktop
      (unstable.discord.override { withVencord = true; })
    ];
  };
}
