{inputs, ...}: let
  username = "nea";
in {
  flake.modules.homeManager."${username}" = {pkgs, ...}: {
    imports = with inputs.self.modules.homeManager; [
      default-settings
    ];
    home.username = "${username}";
    home.packages = with pkgs; [
      htop
    ];
    # user-local binaries installed outside nix (e.g. agy, the Antigravity CLI)
    home.sessionPath = ["$HOME/.local/bin"];

    programs.fish.enable = true;
    programs.git = {
      enable = true;
      signing = {
        key = ""; # TODO
        format = "ssh";
        signByDefault = true;
        signer =
          if pkgs.stdenv.hostPlatform.isDarwin
          then "/Applications/1Password.app/Contents/MacOS/op-ssh-sign"
          else "/run/current-system/sw/bin/op-ssh-sign";
      };
      settings.user = {
        name = "nea";
        email = "git@nea.dev";
      };
    };
  };
}
