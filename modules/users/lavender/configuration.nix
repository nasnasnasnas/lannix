{ inputs, ... }: {
  flake.modules.nixos.lavender = { pkgs, ... }: {
    imports = [ inputs.self.modules.nixos.home-manager ];
    home-manager.users.lavender.imports = [ inputs.self.modules.homeManager.lavender ];

    users.users.lavender = {
      isNormalUser = true;
      shell = pkgs.fish;
    };
    programs.fish.enable = true;
  };
}
