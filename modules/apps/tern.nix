{inputs, ...}: {
  perSystem = {system, ...}: {
    packages.tern = inputs.tern.packages.${system}.tern;
  };

  # mkNixos exposes perSystem packages through the host's pkgs overlay.
  flake.modules.nixos.tern = {pkgs, ...}: {
    environment.systemPackages = [pkgs.tern];
  };
}
