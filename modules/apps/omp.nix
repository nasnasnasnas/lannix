{ inputs, ... }: {
  perSystem = { pkgs, ... }: {
    packages.omp = inputs.omp.packages.${pkgs.stdenv.hostPlatform.system}.default;
  };
}
