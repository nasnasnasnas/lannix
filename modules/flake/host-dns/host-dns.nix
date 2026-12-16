{...}: {
  flake.modules.nixos.host-dns = {lib, ...}: {
    options.host = {
      dns = lib.mkOption {
        default = null;
        description = "Canonical DNS target for this server. External addresses are maintained by DDNS.";
        type = lib.types.nullOr (lib.types.submodule {
          options = {
            target = lib.mkOption {type = lib.types.str;};
            ipv4 = lib.mkOption {
              type = lib.types.nullOr lib.types.str;
              default = null;
            };
            ipv6 = lib.mkOption {
              type = lib.types.nullOr lib.types.str;
              default = null;
            };
            externalAddresses = lib.mkOption {
              type = lib.types.bool;
              default = false;
            };
            alpn = lib.mkOption {
              type = lib.types.listOf lib.types.str;
              default = ["h3" "h2"];
            };
          };
        });
      };
      caddyDomains = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [];
        description = "Caddy origins to alias to this host's canonical DNS target.";
      };
    };
  };
}
