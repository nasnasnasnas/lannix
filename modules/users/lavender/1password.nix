{inputs, ...}: let
  username = "lavender";
in {
  flake.modules.nixos."${username}" = {
    config,
    pkgs,
    ...
  }: {
    programs._1password.enable = true;
    programs._1password-gui.enable = true;
    programs._1password-gui.polkitPolicyOwners = [username];
    # 1Password requires its IPC peer group GID to be > 1000 (matching nixpkgs' 31001/31002).
    users.groups.onepassword-mcp.gid = 31003;
    security.wrappers."1password-mcp" = {
      source = "${config.programs._1password-gui.package}/share/1password/1password-mcp";
      owner = "root";
      group = "onepassword-mcp";
      setuid = false;
      setgid = true;
    };

    environment.etc = {
      "1password/custom_allowed_browsers" = {
        text = ''
          zen-beta
          zen
          vivaldi
        '';
        mode = "0755";
      };
    };
  };
}
