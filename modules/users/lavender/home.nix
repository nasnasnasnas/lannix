{inputs, ...}: let
  username = "lavender";
in {
  flake.modules.homeManager."${username}" = {pkgs, ...}: {
    imports = with inputs.self.modules.homeManager; [
      default-settings
    ];
    home.username = "${username}";
    home.packages = with pkgs; [
      htop
    ];

    programs.fish.enable = true;
    programs.eza = {
      enable = true;
      enableFishIntegration = true;
      icons = "auto";
    };
    programs.zed-editor.enable = true;
    programs.git = {
      enable = true;
      signing = {
        key = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAII/tUwFHraeGdHJFOpus9CmYKOVNulm6OeZlD5VBJfjF";
        format = "ssh";
        signByDefault = true;
        signer =
          if pkgs.stdenv.hostPlatform.isDarwin
          then "/Applications/1Password.app/Contents/MacOS/op-ssh-sign"
          else "/run/current-system/sw/bin/op-ssh-sign";
      };
      settings.user = {
        name = "lavender.sys";
        email = "catgirl@catgirlin.space";
      };
    };
  };
}
