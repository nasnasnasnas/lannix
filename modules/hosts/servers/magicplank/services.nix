{ inputs, ... }:
let
  ingestionAuthFiles = [
    "/etc/caddy/observability/magicbox.auth"
    "/etc/caddy/observability/magicplank.auth"
    "/etc/caddy/observability/remotebox.auth"
    "/etc/caddy/observability/Savannah.auth"
  ];
  matrixAuth = {
    networks = [ "synapse-net" ];
    configSecret = "op://Secrets/Matrix Authentication Service/notesPlain";
    databasePasswordSecret = "op://Secrets/Matrix Authentication Service/database-password";
    sharedSecret = "op://Secrets/Matrix Authentication Service/matrix-secret";
  };
in
{
  flake.modules.nixos.magicplank = inputs.self.lib.mkHostServices {
    dns = {
      target = "magicplank.szpunar.cloud";
      externalAddresses = true;
    };
    caddyNetworkIPv6 = true;
    caddyExtraBackends = [ "auth-service" ];
    # Synapse and its RTC application service live in separate Compose projects.
    externalNetworks = [ "matrix-rtc-net" ];
    caddy = {
      # Expose TURNS and terminate its TLS at layer4, proxying plain to livekit:5349
      # (livekit.yaml has external_tls: true). The cert is provisioned by the cert-primer
      # site in the livekit caddyRaw block.
      extraPorts = [ "5349:5349" ];
      globalOptions = ''
        layer4 {
            :5349 {
                @turns tls sni turn.matrix-rtc.szp.lol
                route @turns {
                    tls
                    proxy livekit:5349
                }
            }
        }
      '';
      extraSites = ''
        # Home Assistant runs off-host at 10.1.0.12:8123; reverse-proxy the public
        # domain to it. (Registered in configuration.nix host.caddyDomains.)
        home.szpunar.cloud {
            reverse_proxy 10.1.0.12:8123
            import access_log

            tls {
                dns cloudflare {env.CF_API_TOKEN}
                resolvers 1.1.1.1
            }
        }

        # Hydra runs on the host; localhost here would be the Caddy container.
        hydra.szpunar.cloud {
            reverse_proxy host.docker.internal:3000
            import access_log

            tls {
                dns cloudflare {env.CF_API_TOKEN}
                resolvers 1.1.1.1
            }
        }
      '';
      envSecrets = {
        CF_API_TOKEN = "op://Secrets/Caddy Cloudflare Token for HTTPS/password";
      };
      fileSecrets = {
        "/etc/caddy/observability/magicbox.auth" =
          "op://Secrets/Observability Ingestion magicbox/caddy-auth";
        "/etc/caddy/observability/magicplank.auth" =
          "op://Secrets/Observability Ingestion magicplank/caddy-auth";
        "/etc/caddy/observability/remotebox.auth" =
          "op://Secrets/Observability Ingestion remotebox/caddy-auth";
        "/etc/caddy/observability/Savannah.auth" =
          "op://Secrets/Observability Ingestion Savannah/caddy-auth";
      };
    };
    projects = with inputs.self.services; {
      nextcloud = {
        services = [
          (nextcloud { domains = [ "https://next.szpunar.cloud" ]; })
          (nextcloud-cron { })
        ];
      };
      forgejo = {
        services = [
          (forgejo {
            domains = [ "https://git.szpunar.cloud" ];
            # IPv4 :2222 is what the router forwards public :22 to. IPv6 has no
            # port forwarding, so publish Forgejo directly on IPv6 :22.
            ports = [ "2222:22" "[::]:22:22" ];
          })
        ];
      };
      attic = {
        services = [
          (atticd { domains = [ "https://attic.szpunar.cloud" ]; })
        ];
      };
      gomuks = {
        services = [
          (gomuks {
            domains = [ "https://leah.gomuks.szpunar.cloud" ];
            dataDir = "/home/magicbox/data/gomuks-leah";
          })
        ];
      };
      open-webui = {
        services = [
          (open-webui {
            domains = [ "https://ai.szpunar.cloud" ];
            envSecrets = {
              OAUTH_CLIENT_ID = "op://Secrets/Open WebUI OAuth/client id";
              OAUTH_CLIENT_SECRET = "op://Secrets/Open WebUI OAuth/client secret";
            };
            oidc = {
              providerUrl = "https://auth.szpunar.cloud/.well-known/openid-configuration";
              redirectUri = "https://ai.szpunar.cloud/oauth/oidc/callback";
              providerName = "Pocket ID";
            };
          })
        ];
      };

      observability = {
        services = [
          (grafana {
            domains = [ "https://grafana.szpunar.cloud" ];
            dataDir = "/home/magicbox/data/grafana";
            envSecrets = {
              GF_SECURITY_ADMIN_PASSWORD = "op://Secrets/Magicbox Grafana/password";
            };
            plugins = [
              "grafana-pyroscope-app"
              "grafana-lokiexplore-app"
              "victoriametrics-logs-datasource"
              "victoriametrics-metrics-datasource"
            ];
          })

          (victoriametrics {
            inherit ingestionAuthFiles;
            domains = [ "https://victoriametrics.szpunar.cloud" ];
            dataDir = "/home/magicbox/data/victoriametrics";
          })

          (victorialogs {
            inherit ingestionAuthFiles;
            domains = [ "https://victorialogs.szpunar.cloud" ];
            dataDir = "/home/magicbox/data/victorialogs";
          })

          (pyroscope {
            domains = [ "https://pyroscope.szpunar.cloud" ];
            dataDir = "/home/magicbox/data/pyroscope";
          })
        ];
      };

      # Synapse / Matrix

      matrix-core = {
        networks = [ "synapse-net" ];
        services = [
          (synapse {
            domains = [
              "https://matrix.szp.lol"
              "https://szp.lol"
            ];
            networks = [
              "synapse-net"
              "matrix-rtc-net"
            ];
            metricsPort = 19000;
            dataDir = "/home/magicbox/data/synapse";
            secretsFragment = "op://Secrets/Synapse Config Secrets/notesPlain";
            signingKeySecret = "op://Secrets/Synapse Signing Key/notesPlain";
            masSharedSecret = matrixAuth.sharedSecret;
            depends_on = {
              synapse-db.condition = "service_healthy";
              matrix-auth.condition = "service_started";
            };
            appserviceRegistrations = {
              "/data/heisenbridge.yaml" = "op://Secrets/Heisenbridge Registration/notesPlain";
              "/data/mautrix-telegram.yaml" = "op://Secrets/Mautrix Telegram Registration/notesPlain";
              "/data/mautrix-signal.yaml" = "op://Secrets/Mautrix Signal Registration/notesPlain";
              "/data/mautrix-discord.yaml" = "op://Secrets/Mautrix Discord Registration/notesPlain";
              "/data/lk-jwt.yaml" = "op://Secrets/Matrix RTC Registration/notesPlain";
            };
          })

          (dedicated-postgres {
            container_name = "synapse-db";
            networks = [ "synapse-net" ];
            dataDir = "/home/magicbox/data/synapse-db";
            db = "synapse";
            user = "synapse";
            initdbArgs = "--encoding=UTF-8 --lc-collate=C --lc-ctype=C";
            envSecrets = {
              POSTGRES_PASSWORD = "op://Secrets/Synapse DB/password";
            };
          })

          (matrix-auth (
            matrixAuth
            // {
              domains = [ "https://matrix-auth.szp.lol" ];
            }
          ))
          (dedicated-postgres {
            container_name = "mas-db";
            networks = [ "synapse-net" ];
            dataDir = "/home/magicbox/data/mas-db";
            db = "mas";
            user = "mas";
            envSecrets.POSTGRES_PASSWORD = matrixAuth.databasePasswordSecret;
          })

          (element-admin {
            domains = [ "https://element-admin.szp.lol" ];
          })
          (ketesa {
            domains = [ "https://ketesa.szp.lol" ];
          })

          (heisenbridge {
            networks = [ "synapse-net" ];
            dataDir = "/home/magicbox/data/heisenbridge";
            configSecret = "op://Secrets/Heisenbridge Registration/notesPlain";
          })
          (heisenbridge {
            media = true;
            domains = [ "https://heisenbridge.szp.lol" ];
            networks = [ "synapse-net" ];
            dataDir = "/home/magicbox/data/heisenbridge";
            configSecret = "op://Secrets/Heisenbridge Registration/notesPlain";
          })

          (mautrix {
            bridge = "telegram";
            networks = [ "synapse-net" ];
            dataDir = "/home/magicbox/data/mautrix-telegram";
          })
          (mautrix {
            bridge = "signal";
            networks = [ "synapse-net" ];
            dataDir = "/home/magicbox/data/mautrix-signal";
          })
          (mautrix {
            bridge = "discord";
            domains = [ "https://mautrix-discord.szp.lol" ];
            webPort = 29334;
            networks = [ "synapse-net" ];
            dataDir = "/home/magicbox/data/mautrix-discord";
          })
        ];
      };

      # Matrix RTC

      matrix-rtc = {
        services = [
          (lk-jwt {
            networks = [ "matrix-rtc-net" ];
            livekitUrl = "wss://matrix-rtc.szp.lol/livekit/sfu";
            serverName = "szp.lol";
            registrationSecret = "op://Secrets/Matrix RTC Registration/notesPlain";
            envSecrets = {
              LIVEKIT_KEY = "op://Secrets/LiveKit/key";
              LIVEKIT_SECRET = "op://Secrets/LiveKit/secret";
            };
            environment = {
              LIVEKIT_REMOTE_CAN_PUBLISH_HOMESERVERS = "*";
            };
          })
          (livekit {
            domains = [
              "https://matrix-rtc.szp.lol"
              "https://turn.matrix-rtc.szp.lol"
            ];
            configSecret = "op://Secrets/LiveKit Config/notesPlain";
          })
        ];
      };

      # Sharkey

      sharkey = {
        networks = [ "sharkey-net" ];
        services = [
          (sharkey {
            domains = [ "https://social.szp.lol" ];
            networks = [ "sharkey-net" ];
            dataDir = "/home/magicbox/data/sharkey/files";
            configSecret = "op://Secrets/Sharkey Config/notesPlain";
          })
          (dedicated-postgres {
            container_name = "sharkey-db";
            image = "groonga/pgroonga:4.0.1-alpine-17";
            networks = [ "sharkey-net" ];
            dataDir = "/home/magicbox/data/sharkey-db";
            db = "misskey";
            user = "example-misskey-user";
            envSecrets = {
              POSTGRES_PASSWORD = "op://Secrets/Sharkey DB/password";
            };
          })
          (redis {
            container_name = "sharkey-redis";
            networks = [ "sharkey-net" ];
            dataDir = "/home/magicbox/data/sharkey-redis";
          })
        ];
      };

      immich = {
        networks = [ "immich-net" ];
        services = [
          (immich {
            domains = [ "https://immich.szpunar.cloud" ];
            networks = [ "immich-net" ];
            dataDir = "/home/magicbox/data/immich";
            dbPasswordSecret = "op://Secrets/Immich DB/password";
            devices = [ "/dev/dri:/dev/dri" ];
            volumes = [ "/home/magicbox/data/immich-external:/external-libraries" ];
          })
          (immich-machine-learning {
            networks = [ "immich-net" ];
            cacheDir = "/home/magicbox/data/immich-model-cache";
            environment = {
              MACHINE_LEARNING_MODEL_REVISION = "v2";
            };
          })
          (dedicated-postgres {
            container_name = "immich-db";
            image = inputs.self.lib.image "ghcr.io/immich-app/postgres:14-vectorchord0.4.3-pgvectors0.2.0";
            networks = [ "immich-net" ];
            dataDir = "/home/magicbox/data/immich-db";
            db = "immich";
            user = "immich";
            initdbArgs = "--data-checksums";
            envSecrets = {
              POSTGRES_PASSWORD = "op://Secrets/Immich DB/password";
            };
            environment = {
              DB_STORAGE_TYPE = "SSD";
            };
            extraVolumes = [
              {
                type = "tmpfs";
                target = "/dev/shm";
                tmpfs = {
                  size = 134217728;
                };
              }
            ];
          })
          (redis {
            container_name = "immich-redis";
            image = inputs.self.lib.image "valkey/valkey";
            networks = [ "immich-net" ];
            dataDir = "/home/magicbox/data/immich-redis";
          })
        ];
      };
    };
  };
}
