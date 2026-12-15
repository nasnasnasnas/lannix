{ inputs, ... }: {
  # Host-local files contribute directly to lilac; imports select shared features.
  flake.modules.nixos.lilac = {
    imports = with inputs.self.modules.nixos; [
      home-manager
      lavender
      lavender-desktop
    ];
    home-manager.users.lavender.imports = [ inputs.self.modules.homeManager.lavender-lilac ];
    system.stateVersion = "25.05";
  };
}
