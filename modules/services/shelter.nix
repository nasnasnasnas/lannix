{config, lib, ...}: {
  flake.services.shelter = {
    domains ? [],
    networks ? [],
    image ? config.flake.lib.image "alpine",
    appDir ? "/srv/shelter",
    dataDir ? "/home/magicbox/data/shelter",
    caddyRaw ? null,
    envSecrets ? {},
    environment ? {},
  }:
    {
      inherit domains networks envSecrets image;
      container_name = "shelter";
      restart = "unless-stopped";
      user = "1000:100";
      caddy_port = 7070;
      command = ["/bin/sh" "-c" ''
        export TREAT_TEST_BUN_BUILD_FINGERPRINT="$$(sed -n 's/.*"fingerprint": *"\([0-9a-f]*\)".*/\1/p' ${appDir}/.treat-local/config.json)"
        exec ${appDir}/target/release/shelter-server
      ''];
      environment =
        {
          SHELTER_DATA = "/data";
          SHELTER_LISTEN = "0.0.0.0:7070";
          TREAT_TEST_BUN_ARTIFACT = "${appDir}/.treat-local/lib/libtreat_runtime_bun.so";
          SSL_CERT_FILE = "/etc/ssl/certs/ca-certificates.crt";
        }
        // environment;
      volumes = [
        "/nix/store:/nix/store:ro"
        "${appDir}:${appDir}"
        "${dataDir}:/data"
      ];
    }
    // lib.optionalAttrs (caddyRaw != null) {inherit caddyRaw;};
}