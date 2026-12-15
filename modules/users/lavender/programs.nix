{inputs, ...}: let
  username = "lavender";
in {
  flake.modules.nixos."${username}" = {pkgs, ...}: {
    # Install firefox.
    programs.firefox.enable = true;
    programs.kdeconnect.enable = true;
    programs.localsend.enable = true;

    programs.zsh.enable = true;

    programs.niri.enable = true;

    programs.direnv.enable = true;

    programs.librepods.enable = true;
    users.users."${username}".extraGroups = ["librepods"];
  };
}
