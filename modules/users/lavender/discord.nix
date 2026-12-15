{
  inputs,
  self,
  ...
}: let
  username = "lavender";
in {
  flake.modules.nixos."${username}" = {pkgs, ...}: {
    # Discord Phoenix (alpha native client) with the Sunbird mod loader, as its
    # own "Sunbird" entry beside regular Discord.
    imports = with inputs.self.modules.nixos; [
      discord-phoenix
    ];

    environment.systemPackages = with pkgs; [
      unstable.vesktop
      (unstable.discord.override {
        # withOpenASAR = true; # complementary
        withVencord = true;
      })
    ];
  };
}
