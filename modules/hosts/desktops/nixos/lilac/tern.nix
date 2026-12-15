{ inputs, ... }: {
  flake.modules.nixos.lilac = {
    imports = [ inputs.self.modules.nixos.tern ];

    # The downloaded ABKit helpers use the generic /lib64 interpreter and
    # need libstdc++ from the host; they are not patched by Nix.
    programs.nix-ld.enable = true;
  };
}
