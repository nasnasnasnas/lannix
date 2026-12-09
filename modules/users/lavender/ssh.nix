{inputs, ...}: let
  username = "lavender";
in {
  flake.modules.homeManager."${username}" = {pkgs, ...}: {
    programs.ssh = {
      enable = true;
      includes = ["~/.ssh/1Password/config"];
      enableDefaultConfig = false;
      settings = {
        "*" = {
          IdentityAgent = "~/.1password/agent.sock";
        };

        "git.nixium.dev" = {
          Port = 222;
        };

        "Pillar-of-Autumn" = {
          Host = "10.20.2.7";
          Port = 6144;
        };
      };
    };
  };
}
