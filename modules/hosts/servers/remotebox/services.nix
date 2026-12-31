{inputs, ...}: let
  splashcatService = inputs.self.services.splashcat {
    live = true;
    checkoutEnabled = true;
  };
in {
  flake.modules.nixos.remotebox = inputs.self.lib.mkHostServices {
    dns = {
      target = "remotebox.szpunar.cloud";
      ipv4 = "45.8.201.111";
    };
    caddyExtraBackends = ["wokecraft-monitor"] ++ splashcatService.caddyExtraBackends;
    caddy = splashcatService.caddy // {
      envSecrets = {
        CF_API_TOKEN = "op://Secrets/Caddy Cloudflare Token for HTTPS/password";
      };
      # RomM runs on magicbox; its Caddy serves this name to us over Tailscale.
      # (Registered in configuration.nix host.caddyDomains.)
      extraSites = splashcatService.caddy.extraSites + ''
        https://romm.szp.lol {
            encode
            import access_log
            reverse_proxy https://100.83.201.118 {
                # Caddy otherwise sends the upstream address as Host.
                header_up Host {host}
                transport http {
                    tls_server_name romm.szp.lol
                }
            }

            tls {
                dns cloudflare {env.CF_API_TOKEN}
                propagation_timeout 10m
                resolvers 1.1.1.1
            }
        }
      '';
    };
    projects = {
      splashcat = splashcatService.project;
      helloworld = {
        services = with inputs.self.services; [
          (helloworld {domains = ["https://helloworld.szpunar.cloud"];})
        ];
      };
      ntfy = {
        services = with inputs.self.services; [
          (ntfy {
            domains = ["https://ntfy.szpunar.cloud"];
            environment = {
              NTFY_BASE_URL = "https://ntfy.szpunar.cloud";
              NTFY_BEHIND_PROXY = "true";
              NTFY_AUTH_FILE = "/var/cache/ntfy/auth.db";
              NTFY_AUTH_DEFAULT_ACCESS = "deny-all";
              NTFY_ENABLE_LOGIN = "true";
              NTFY_REQUIRE_LOGIN = "true";
              NTFY_ATTACHMENT_CACHE_DIR = "/var/cache/ntfy/attachments";
              NTFY_CACHE_FILE = "/var/cache/ntfy/cache.db";
              NTFY_UPSTREAM_BASE_URL = "https://ntfy.sh";
              NTFY_AUTH_USERS = "lavender:$$2b$$10$$N2R2AHYr0XXYNxs7.72h6O7HiniUKwTGSlHGVBL9db4jZ2nY7J2HG:admin,nea:$$2b$$10$$XqpuxjeIEHpIqigSdaU0o.3DlgaQWjRtj.IAan3D5JUvqU87LZdmK:admin";
              NTFY_AUTH_ACCESS = "*:*:write-only,*:public-*:read-write";
            };
          })
        ];
      };
      pocket-id = {
        services = with inputs.self.services; [
          (pocket-id {domains = ["https://auth.szpunar.cloud"];})
        ];
      };
      picturesplace = {
        services = with inputs.self.services; [
          (picturesplace {
            domains = ["https://pictures.place"];
            dataDir = "/home/magicbox/data/picturesplace";
            envSecrets = {
              BETTER_AUTH_SECRET = "op://Secrets/pictures.place Production Secrets/Better Auth Secret";
              BETTER_AUTH_API_KEY = "op://Secrets/pictures.place Production Secrets/Better Auth API Key";
              POSTMARK_API_KEY = "op://Secrets/pictures.place Production Secrets/Postmark API Key";
              R2_ACCESS_KEY_ID = "op://Secrets/pictures.place Production Secrets/R2 Access Key ID";
              R2_SECRET_ACCESS_KEY = "op://Secrets/pictures.place Production Secrets/R2 Access Key";
              ANTHROPIC_API_KEY = "op://Secrets/pictures.place Production Secrets/Anthropic API Key";
              XWEATHER_CLIENT_ID = "op://Secrets/pictures.place Production Secrets/Xweather Client ID";
              XWEATHER_CLIENT_SECRET = "op://Secrets/pictures.place Production Secrets/Xweather Client Secret";
            };
            environment = {
              QUEUE_DB = "/data/queue.db";
              DATABASE_URL = "file:/data/data.db";
              BETTER_AUTH_URL = "https://pictures.place";
              POSTMARK_FROM_EMAIL = "noreply@pictures.place";
              IDLE_TIMEOUT = "120";
              R2_ENDPOINT = "https://fbabfa5497ca37a8a9182de4c40d5ff9.r2.cloudflarestorage.com";
              R2_PUBLIC_URL = "https://uploads.pictures.place";
              R2_BUCKET_NAME = "pictures-place";
              CF_TRANSFORM_BASE_URL = "https://uploads.pictures.place";
            };
          })
        ];
      };
      realtime = {
        services = with inputs.self.services; [
          (realtime-md {
            domains = ["https://realtime.szpunar.cloud"];
            envSecrets = {
              OIDC_CLIENT_ID = "op://Secrets/Realtime.md Production Secrets/OIDC Client ID";
              OIDC_CLIENT_SECRET = "op://Secrets/Realtime.md Production Secrets/OIDC Client Secret";
              YSWEET_AUTH_KEY = "op://Secrets/Realtime.md Production Secrets/Ysweet Auth Key";
            };
            environment = {
              OIDC_MODE = "oidc";
              OIDC_ISSUER = "https://auth.szpunar.cloud";
              PUBLIC_BASE_URL = "https://realtime.szpunar.cloud";
            };
          })
        ];
      };
      umami = {
        services = with inputs.self.services; [
          (umami {domains = ["https://umami.szpunar.cloud"];})
        ];
      };
      minecraft = {
        services = with inputs.self.services; [
          (minecraft {
            container_name = "wokecraft";
            domains = ["https://wokecraft.szpunar.cloud"];
            caddyPort = 8100;
            dataDir = "/home/magicbox/data/wokecraft";
            pack = "wokecraft";
            loaderVersion = "21.1.247";
            memory = "6G";
            ports = ["127.0.0.1:19565:19565"];
            environment = {
              DIFFICULTY = "normal";
              ENABLE_WHITELIST = "true";
              WHITELIST = "neasgay,vaivoe,limboLegion,fujisaki_chihiro,beatmania_iidx,silicasandwhich,ceramiccryptid,_MACOSX,BridgingGirl";
              OPS = "neasgay,vaivoe";
              ENABLE_QUERY = "true";
              MOTD = "\\u00A7b\\u00A7lWo\\u00A7d\\u00A7lke\\u00A7f\\u00A7lcr\\u00A7d\\u00A7laf\\u00A7b\\u00A7lt!";
              REMOVE_OLD_MODS = "true";
              ENFORCE_SECURE_PROFILE = "false";
            };
          })
          (minecraft-monitor {
            container_name = "wokecraft-monitor";
            serverHost = "wokecraft";
          })
        ];
      };

      uptime-kuma = {
        services = with inputs.self.services; [
          (uptime-kuma {
            container_name = "uptime-kuma-system-151";
            domains = ["https://uptime-kuma.system-151.szpunar.cloud"];
            dataDir = "/home/magicbox/data/uptime-kuma-system-151";
          })

          (uptime-kuma {
            container_name = "uptime-kuma";
            domains = ["https://status.szpunar.cloud"];
            dataDir = "/home/magicbox/data/uptime-kuma";
          })
        ];
      };

      shelter = {
        services = with inputs.self.services; [
          (shelter {
            domains = ["https://shelter.webscale.now"];
            envSecrets.GITHUB_CLIENT_SECRET = "op://Secrets/Shelter Production Secrets/credential";
            environment = {
              SHELTER_ORIGIN = "https://shelter.webscale.now";
              GITHUB_CLIENT_ID = "Ov23liwNN2lagFDFP5EJ";
              SHELTER_ADMIN_GITHUB_LOGINS = "nealol,lavender-sys";
              SHELTER_CACHE_MIB = "256";
              SHELTER_CLONE_CACHE_MIB = "128";
            };
          })
        ];
      };

      mollysocket = {
        services = with inputs.self.services; [
          (mollysocket {
            domains = ["https://mollysocket.szpunar.cloud"];
            dataDir = "/home/magicbox/data/mollysocket";
            environment = {
              MOLLY_ALLOWED_UUIDS = ''
                ["6473b563-46c7-4656-8b6f-04c9862da699"]
              '';
            };
            envSecrets = {
              MOLLY_VAPID_PRIVKEY = "op://Secrets/MollySocket Secrets/VAPID Key";
            };
          })
        ];
      };
    };
  };
}
