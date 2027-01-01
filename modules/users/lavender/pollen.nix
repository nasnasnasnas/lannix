{inputs, ...}:
let
  username = "lavender";
  pluginRoot = ./pollen/plugins;
  entries = builtins.readDir pluginRoot;
  pluginFolders = builtins.filter (
    name:
      entries.${name} == "directory"
      && builtins.pathExists (pluginRoot + "/${name}/plugin.toml")
  ) (builtins.attrNames entries);
  pluginIds = map (name: (builtins.fromTOML (builtins.readFile (pluginRoot + "/${name}/plugin.toml"))).id) pluginFolders;
  generated = import ./_pollen-config.nix;
in
{
  # Linux-only home manager bits (pollen desktop config, local plugins and sync).

  flake.modules.homeManager."${username}-linux" = {
    lib,
    pkgs,
    ...
  }: let
    settings = lib.recursiveUpdate generated {
      shell.avatar_path = "${./pfp.jpg}";
      wallpaper.default.path = "${./nas-flag-wallpaper.png}";
      plugins.enabled = lib.unique ((generated.plugins.enabled or []) ++ pluginIds);
    };
  in {
    home.packages = [
      inputs.self.packages.${pkgs.stdenv.hostPlatform.system}.pollen-config-sync
    ];

    xdg.configFile."pollen/config.toml".source =
      (pkgs.formats.toml {}).generate "pollen-config.toml" settings;

    # Local Luau plugins: drop <name>/plugin.toml and scripts in
    # modules/users/lavender/pollen/plugins/. Pollen scans this directory as
    # its implicit local source; plugin IDs are enabled automatically above.
    xdg.dataFile = lib.listToAttrs (map (name: {
      name = "pollen/plugins/${name}";
      value.source = pluginRoot + "/${name}";
    }) pluginFolders);
  };
}
