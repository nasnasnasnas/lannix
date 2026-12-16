{
  config,
  inputs,
  lib,
  ...
}: let
  inherit (lib) types mkOption;
  nullable = type: mkOption {
    type = types.nullOr type;
    default = null;
  };
  extra = config.flake.dnsRecords;
  servers = lib.mapAttrs (_: system: let
    host = system.config.host or {};
    domains = lib.unique (host.caddyDomains or []);
    dns = host.dns or null;
  in
    if dns != null then dns // {inherit domains;}
    else if domains == [] then null
    else throw "Caddy domains require host.dns: ${lib.concatStringsSep ", " domains}"
  ) config.flake.nixosConfigurations;
  manifest = {
    inherit extra;
    servers = lib.filterAttrs (_: server: server != null) servers;
    zones = lib.unique (["szpunar.cloud" "nea.rip" "szp.lol" "pictures.place" "webscale.now"] ++ builtins.attrNames extra);
    tokenRef = "op://Secrets/Caddy Cloudflare Token for HTTPS/password";
  };
in {
  options.flake.dnsRecords = mkOption {
    description = "Additional public DNS records by zone. Names are relative (@ for apex); TXT and MX require stable keys.";
    default = {};
    type = types.attrsOf (types.listOf (types.submodule {
      options = {
        name = mkOption {type = types.str;};
        type = mkOption {type = types.enum ["A" "AAAA" "CNAME" "HTTPS" "MX" "TXT"];};
        ttl = mkOption {
          type = types.int;
          default = 1;
        };
        content = nullable types.str;
        priority = nullable types.int;
        target = nullable types.str;
        key = nullable types.str;
      };
    }));
  };

  config.perSystem = {pkgs, ...}: let
    manifestFile = pkgs.writeText "dns.json" (builtins.toJSON manifest);
    bun2nix = inputs.bun2nix.packages.${pkgs.system}.bun2nix;
    client = bun2nix.mkDerivation {
      pname = "dns-client";
      version = "0.1.0";
      src = ./.;
      module = "index.ts";
      bunCompileToBytecode = false;
      bunDeps = bun2nix.fetchBunDeps {bunNix = ./_bun.nix;};
    };
  in {
    packages.dns = pkgs.writeShellApplication {
      name = "dns";
      text = ''
        exec ${lib.getExe client} ${manifestFile} "$@"
      '';
    };
  };
}
