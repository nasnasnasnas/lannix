{inputs, ...}: {
  perSystem = {
    pkgs,
    system,
    ...
  }: {
    packages.pollen-config-sync = pkgs.writeShellApplication {
      name = "pollen-config-sync";
      runtimeInputs = [
        inputs.pollen.packages.${system}.pollen-desktop
        inputs.pollen.packages.${system}.umbriel
        pkgs.alejandra
        pkgs.coreutils
        pkgs.git
        pkgs.nix
        pkgs.nixos-rebuild
      ];
      text =
        ''
          export POLLEN_CONFIG_SYNC_NIXPKGS="${pkgs.path}"
        ''
        + builtins.readFile ./pollen-config-sync.sh;
    };
  };
}
