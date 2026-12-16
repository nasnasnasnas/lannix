{config, ...}: {
  flake.services.forgejo = {
    domains ? [],
    networks ? [],
    image ? config.flake.lib.image "codeberg.org/forgejo/forgejo",
    volumes ? [],
    dataDir ? "/home/magicbox/data/forgejo",
    ports ? [ "2222:22" ],
  }: {
    inherit domains;
    container_name = "forgejo";
    postgres = true;
    postgresEnv = {
      host = "FORGEJO__database__HOST";
      database = "FORGEJO__database__NAME";
      user = "FORGEJO__database__USER";
      passwordFile = "FORGEJO__database__PASSWD__FILE";
    };
    environment = {
      USER_UID = 1000;
      USER_GID = 1000;
      FORGEJO__database__DB_TYPE = "postgres";
    };
    inherit image;
    restart = "unless-stopped";
    caddy_port = 3000;
    inherit ports;
    inherit networks;
    volumes = volumes ++ ["${dataDir}:/data" "/etc/localtime:/etc/localtime:ro"];
    healthcheck = {
      test = ["CMD" "wget" "-q" "-O" "/dev/null" "http://127.0.0.1:3000/api/healthz"];
      interval = "30s";
      timeout = "5s";
      retries = 5;
      start_period = "120s";
    };
  };
}
