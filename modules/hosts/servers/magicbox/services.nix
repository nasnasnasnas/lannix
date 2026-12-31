{inputs, ...}: {
  flake.modules.nixos.magicbox = inputs.self.lib.mkHostServices {
    dns = {
      target = "magicbox.szpunar.cloud";
      ipv4 = "10.177.177.117";
    };
    caddy = {
      envSecrets = {
        CF_API_TOKEN = "op://Secrets/Caddy Cloudflare Token for HTTPS/password";
      };
      # Public RomM name. DNS points at remotebox, which proxies here over Tailscale,
      # so this is not a service domain (those get DNS records for this host).
      extraSites = ''
        https://romm.szp.lol {
            import access_log
            reverse_proxy romm:8080 {
                # Keep the visitor address remotebox reports.
                trusted_proxies 100.117.147.116
            }

            tls {
                dns cloudflare {env.CF_API_TOKEN}
                propagation_timeout 10m
                resolvers 1.1.1.1
            }
        }
      '';
    };
    externalNetworks = ["magicbox-network"];
    projects = with inputs.self.services; {
      media = {
        networks = ["zurg"];
        services = [
          # Zurg and its rclone mount are disabled for now.
          # (zurg {
          #   networks = ["zurg"];
          #   volumes = [
          #     "/home/magicbox/config/zurg-testing/config.yml:/app/config.yml"
          #     "/home/magicbox/data/zurg-testing:/app/data"
          #   ];
          # })
          #
          # (zurg-rclone {
          #   networks = ["zurg"];
          #   volumes = [
          #     "/mnt/zurg:/data:rshared"
          #     "/home/magicbox/config/zurg-testing/rclone.conf:/config/rclone/rclone.conf"
          #   ];
          # })

          (nzbdav {
            domains = ["https://nzbdav.szpunar.cloud" "https://nzbdav.nea.rip"];
            networks = ["magicbox-network"];
            configDir = "/home/magicbox/config/nzbdav";
            volumes = [
              "/mnt/nzbdav:/mnt/nzbdav:rshared"
              "/mnt/extra/media:/data"
            ];
          })

          (nzbdav-rclone {
            networks = ["magicbox-network"];
            volumes = [
              "/mnt/nzbdav:/mnt/nzbdav:rshared"
              "/home/magicbox/config/rclone-nzbdav/rclone.conf:/config/rclone/rclone.conf"
            ];
          })

          (jellyfin {
            domains = ["https://stream.szpunar.cloud" "https://stream.nea.rip" "https://jf.nea.rip"];
            networks = ["magicbox-network"];
            nvidia = true;
            # Restore with zurg above.
            # depends_on = {
            #   zurg = {condition = "service_healthy";};
            #   rclone = {condition = "service_healthy";};
            # };
            volumes = [
              "/home/magicbox/config/jellyfin:/config"
              "/home/magicbox/data/jellyfin:/cache"
              "/mnt/extra/media:/data"
              "/home/magicbox/manual-media:/data-ro"
              "/mnt/zurg:/media:rshared"
              "/mnt/nzbdav:/mnt/nzbdav:rshared"
            ];
          })
        ];
      };
      termix = {
        services = [
          (termix {
            domains = ["https://termix.szpunar.cloud" "https://termix.nea.rip"];
            networks = ["magicbox-network"];
            dataDir = "/home/magicbox/data/termix";
          })
        ];
      };
      prowlarr = {
        services = [
          (prowlarr {
            domains = ["https://prowlarr.szpunar.cloud" "https://prowlarr.nea.rip"];
            networks = ["magicbox-network"];
            configDir = "/home/magicbox/config/prowlarr";
          })
        ];
      };
      sonarr = {
        services = [
          (sonarr {
            domains = ["https://sonarr.szpunar.cloud" "https://sonarr.nea.rip"];
            networks = ["magicbox-network"];
            configDir = "/home/magicbox/config/sonarr";
            volumes = [
              "/mnt/extra/media:/data"
              "/mnt/nzbdav:/mnt/nzbdav:rshared"
            ];
          })
        ];
      };
      radarr = {
        services = [
          (radarr {
            domains = ["https://radarr.szpunar.cloud" "https://radarr.nea.rip"];
            networks = ["magicbox-network"];
            configDir = "/home/magicbox/config/radarr";
            volumes = [
              "/mnt/extra/media:/data"
              "/mnt/nzbdav:/mnt/nzbdav:rshared"
            ];
          })
        ];
      };
      lidarr = {
        services = [
          (lidarr {
            domains = ["https://lidarr.szpunar.cloud" "https://lidarr.nea.rip"];
            networks = ["magicbox-network"];
            configDir = "/home/magicbox/config/lidarr";
            volumes = [
              "/mnt/extra/media:/data"
              "/mnt/nzbdav:/mnt/nzbdav:rshared"
            ];
          })
        ];
      };
      mylar = {
        services = [
          (mylar {
            domains = ["https://mylar.szpunar.cloud" "https://mylar.nea.rip"];
            networks = ["magicbox-network"];
            configDir = "/home/magicbox/config/mylar";
            volumes = [
              "/mnt/extra/media:/data"
              "/mnt/nzbdav:/mnt/nzbdav:rshared"
            ];
          })
        ];
      };
      bazarr = {
        services = [
          (bazarr {
            domains = ["https://bazarr.szpunar.cloud" "https://bazarr.nea.rip"];
            networks = ["magicbox-network"];
            configDir = "/home/magicbox/config/bazarr";
            ports = ["6767:6767"];
            volumes = [
              "/mnt/extra/media:/data"
              "/mnt/nzbdav:/mnt/nzbdav:rshared"
            ];
          })
        ];
      };
      sabnzbd = {
        services = [
          (sabnzbd {
            domains = ["https://sabnzbd.szpunar.cloud" "https://sabnzbd.nea.rip"];
            networks = ["magicbox-network"];
            configDir = "/home/magicbox/config/sabnzbd";
            volumes = [
              "/mnt/extra/media/usenet:/data/usenet:rw"
            ];
          })
        ];
      };
      romm = {
        networks = ["romm-net"];
        services = [
          (romm {
            domains = ["https://romm.szpunar.cloud"];
            networks = ["romm-net"];
            dataDir = "/var/lib/romm";
            romsDir = "/home/magicbox/gayming";
            dbHost = "romm-db";
            dbPasswordFile = "/var/lib/romm/secrets/db-password";
            authSecretKeyFile = "/var/lib/romm/secrets/auth-secret-key";
            settings = {
              # A 3DS compression tool, not a platform.
              exclude.platforms = ["z3ds"];
              system.platforms = {
                ds = "nds";
                ps1 = "psx";
              };
            };
            environment = {
              TZ = "America/Indiana/Indianapolis";
              ROMM_BASE_URL = "https://romm.szp.lol";
              ROMM_SESSION_SECURE_COOKIE = "true";
            };
            envSecrets = {
              IGDB_CLIENT_ID = "op://Secrets/RomM Metadata Providers/IGDB Client ID";
              IGDB_CLIENT_SECRET = "op://Secrets/RomM Metadata Providers/IGDB Client Secret";
              STEAMGRIDDB_API_KEY = "op://Secrets/RomM Metadata Providers/SteamGridDB API Key";
              RETROACHIEVEMENTS_API_KEY = "op://Secrets/RomM Metadata Providers/RetroAchievements API Key";
            };
          })
          (dedicated-postgres {
            container_name = "romm-db";
            networks = ["romm-net"];
            dataDir = "/var/lib/romm/postgres";
            db = "romm";
            user = "romm";
            environment.POSTGRES_PASSWORD_FILE = "/run/secrets/db_password";
            extraVolumes = ["/var/lib/romm/secrets/db-password:/run/secrets/db_password:ro"];
          })
        ];
      };
      postgres = {
        services = [
          (postgres {
            networks = ["magicbox-network"];
            restart = "unless-stopped";
            user = "1000:100";
            ports = ["5432:5432"];
            dataDir = "/home/magicbox/data/postgres";
            configDir = "/home/magicbox/config/postgres";
            fileSecrets = {
              "/etc/postgresql/passwd" = "op://Secrets/MagicBox Container Postgres/password";
            };
            environment = {
              PUID = "1000";
              PGID = "100";
              TZ = "America/Indiana/Indianapolis";
              POSTGRES_PASSWORD_FILE = "/etc/postgresql/passwd";
            };
          })
        ];
      };
    };
  };
}
