{inputs, ...}: {
  flake.modules.nixos.opnix = {
    key = "lannix/opnix/nixos";
    imports = [
      inputs.opnix.nixosModules.default
    ];

    services.onepassword-secrets.tokenFile = "/etc/op-token";
  };
  flake.modules.darwin.opnix = {
    imports = [
      inputs.opnix.darwinModules.default
    ];
  };
}
