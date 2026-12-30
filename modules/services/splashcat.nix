{ config, lib, ... }:
let
  origin = "splashcat-origin.remotebox.szpunar.cloud";
  privateNetwork = "splashcat-private";
  tls = token: ''
    import access_log
    tls {
      dns cloudflare {env.${token}}
      propagation_timeout 10m
      resolvers 1.1.1.1
    }
  '';
  assetPaths = ''
    @assets path /static/* /battles/api/schemas/* /api/schemas/*
    handle @assets {
      reverse_proxy splashcat-assets:8081
    }
  '';
  secretNames = [
    "SECRET_KEY"
    "GITHUB_SPONSORS_WEBHOOK_TOKEN"
    "GITHUB_OAUTH_CLIENT_ID"
    "GITHUB_OAUTH_CLIENT_SECRET"
    "GITHUB_PERSONAL_ACCESS_TOKEN"
    "B2_ACCESS_KEY_ID"
    "B2_SECRET_ACCESS_KEY"
    "BUNNY_NET_DATA_EXPORTS_TOKEN"
    "BUNNY_VIDEO_API_KEY"
    "HCAPTCHA_SECRET_KEY"
    "POSTMARK_SERVER_TOKEN"
    "SENTRY_DSN"
    "INDEXNOW_API_KEY"
    "STRIPE_SECRET_KEY"
    "STRIPE_WEBHOOK_SECRET"
    "STRIPE_CUSTOMIZATION_PRICE_ID"
    "STRIPE_LEGACY_PRICE_IDS"
    "STRIPE_PORTAL_CONFIGURATION_ID"
  ];
  secretRefs = lib.genAttrs secretNames (
    name: "op://Secrets/Splashcat Production Secrets/${name}"
  );
  httpHealth = test: {
    inherit test;
    interval = "30s";
    timeout = "5s";
    retries = 3;
    start_period = "15s";
  };
in {
  flake.services.splashcat = {
    live,
    checkoutEnabled,
    assetsImage ? config.flake.lib.image "ghcr.io/splashcat-ink/splashcat-assets",
    rendererImage ? config.flake.lib.image "ghcr.io/splashcat-ink/splashcat-image-render",
    webImage ? config.flake.lib.image "ghcr.io/splashcat-ink/splashcat",
  }: let
    django = {
      image = webImage;
      networks = [privateNetwork];
      postgres = true;
      postgresEnv = {
        overrideDatabase = "splashcat";
        url = "DATABASE_URL";
        urlScheme = "postgresql";
      };
      environment = {
        DEBUG = "False";
        DJANGO_ALLOWED_HOSTS = "splashcat.ink,127.0.0.1";
        BUNNY_VIDEO_LIBRARY_ID = "140045";
        REDIS_URL = "redis://splashcat-redis:6379/0";
      };
    };
    runApp = django // {
      restart = "always";
      envSecrets = lib.filterAttrs (name: _: !(lib.hasPrefix "STRIPE_" name)) secretRefs;
      depends_on = {
        splashcat-migrate.condition = "service_completed_successfully";
        splashcat-redis.condition = "service_healthy";
      };
    };
  in {
    caddyExtraBackends = ["splashcat-assets"] ++ lib.optional live "splashcat-web";
    caddy = {
      extraSites = ''
        https://splashcat.ink {
          encode
          ${tls "CF_API_TOKEN"}
          ${if live then ''
            ${assetPaths}
            handle {
              reverse_proxy splashcat-web:8080
            }
          '' else ''
            header Retry-After 300
            respond "Splashcat is temporarily unavailable for maintenance." 503
          ''}
        }
      '';
    };
    project = {
      networks = [privateNetwork];
      services = [
        ((config.flake.services.redis {
          container_name = "splashcat-redis";
          networks = [privateNetwork];
          dataDir = "/home/magicbox/data/splashcat/redis";
        }) // {
          command = ["redis-server" "--appendonly" "yes" "--appendfsync" "everysec" "--maxmemory-policy" "noeviction"];
        })
        {
          container_name = "splashcat-assets";
          image = assetsImage;
          restart = "always";
        }
        {
          container_name = "splashcat-renderer";
          image = rendererImage;
          domains = ["https://${origin}"];
          caddy_port = 3000;
          caddyRaw = ''
            https://${origin} {
              encode
              ${tls "CF_API_TOKEN"}
              handle /static/* {
                reverse_proxy splashcat-assets:8081
              }
              @renderer path /image-render /image-render/*
              handle @renderer {
                reverse_proxy splashcat-renderer:3000
              }
              handle {
                respond 404
              }
            }
          '';
          restart = "always";
          environment.SPLASHCAT_ORIGIN = "https://splashcat.ink";
          healthcheck = httpHealth [
            "CMD" "deno" "eval" ''const res = await fetch("http://127.0.0.1:3000/image-render"); if (!res.ok) Deno.exit(1);''
          ];
          out = {
            security_opt = ["no-new-privileges:true"];
            cap_drop = ["ALL"];
            mem_limit = "2g";
            pids_limit = 256;
          };
        }
      ] ++ lib.optionals live [
        (django // {
          container_name = "splashcat-migrate";
          command = ["python" "manage.py" "migrate" "--noinput"];
          restart = "no";
          envSecrets.SECRET_KEY = secretRefs.SECRET_KEY;
        })
        (runApp // {
          container_name = "splashcat-web";
          envSecrets = secretRefs;
          environment = django.environment // {
            STRIPE_CHECKOUT_ENABLED = if checkoutEnabled then "True" else "False";
          };
          command = ["daphne" "-b" "0.0.0.0" "-p" "8080" "--proxy-headers" "splashcat.asgi:application"];
          healthcheck = httpHealth [
            "CMD" "python" "-c"
            "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8080/ready-check/', timeout=7).close()"
          ] // {
            timeout = "8s";
          };
        })
        (runApp // {
          container_name = "splashcat-worker";
          command = ["celery" "-A" "splashcat" "worker" "-l" "INFO" "-B" "-P" "solo" "--without-gossip" "--without-mingle" "--without-heartbeat"];
          out.stop_grace_period = "60s";
        })
      ];
    };
  };
}
