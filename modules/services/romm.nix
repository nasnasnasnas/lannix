{config, ...}: {
  flake.services.romm = {
    domains ? [],
    networks ? [],
    image ? config.flake.lib.image "rommapp/romm",
    dataDir,
    # Laid out as {platform}/{game}. Mounted read-only.
    romsDir,
    # RomM's config.yml as an attrset (JSON is valid YAML).
    settings ? {},
    dbHost,
    dbPasswordFile,
    authSecretKeyFile,
    environment ? {},
    envSecrets ? {},
    volumes ? [],
  }: {
    container_name = "romm";
    inherit domains image networks envSecrets;
    restart = "unless-stopped";
    caddy_port = 8080;
    depends_on.${dbHost}.condition = "service_healthy";
    environment =
      {
        ROMM_DB_DRIVER = "postgresql";
        DB_HOST = dbHost;
        DB_PORT = "5432";
        DB_NAME = "romm";
        DB_USER = "romm";
        DB_PASSWD_FILE = "/run/secrets/db_password";
        ROMM_AUTH_SECRET_KEY_FILE = "/run/secrets/auth_secret_key";
        HASHEOUS_API_ENABLED = "true";
      }
      // environment;
    volumes =
      [
        "${romsDir}:/romm/library/roms:ro"
        "${dataDir}/bios:/romm/library/bios"
        "${dataDir}/resources:/romm/resources"
        "${dataDir}/assets:/romm/assets"
        "${dataDir}/redis:/redis-data"
        "${builtins.toFile "romm-config.yml" (builtins.toJSON settings)}:/romm/config/config.yml:ro"
        "${dbPasswordFile}:/run/secrets/db_password:ro"
        "${authSecretKeyFile}:/run/secrets/auth_secret_key:ro"
      ]
      ++ volumes;
    healthcheck = {
      test = ["CMD" "curl" "-fsS" "http://127.0.0.1:8080/api/heartbeat"];
      interval = "30s";
      timeout = "10s";
      retries = 5;
      start_period = "120s";
    };
  };
}
