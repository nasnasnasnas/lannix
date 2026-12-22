{inputs, ...}: {
  flake.modules.nixos.Savannah = {pkgs, ...}: {
    imports = [
      inputs.self.modules.nixos.arion
    ];

    services.onepassword-secrets = {
      enable = true;
      secrets = {
        forgejoRunnerToken = {
          path = "/var/lib/opnix/secrets/forgejo-runner/token";
          reference = "op://Secrets/Savannah Forgejo Runner Token/credential";
          mode = "0640";
        };
      };
    };

    virtualisation.arion.projects."forgejo-dind".settings.services."forgejo-dind".service = {
      restart = "unless-stopped";
      container_name = "forgejo-dind";
      image = "docker:dind";
      privileged = true;
      command = ["dockerd" "-H" "tcp://0.0.0.0:2375" "--tls=false"];
      ports = ["127.0.0.1:2376:2375"];
    };

    services.forgejo-runner = {
      instances.forgejo = {
        enable = true;
        settings.server.connections.default.uuid = "deaeeff2-26d8-4692-9a65-7b5283486b33";
        secrets.server.connections.default.token_url = "/var/lib/opnix/secrets/forgejo-runner/token";
        url = "https://git.szpunar.cloud/";
        labels = [
          "node-22:docker://node:22-bookworm"
          "nixos-latest:docker://nixos/nix"
          "bun-latest:docker://oven/bun:latest"
          "debian-latest:docker://debian:latest"
          "ubuntu-latest:docker://ubuntu:latest"
          "rust-latest:docker://rust:latest"
          "native-Savannah:host"
        ];
        hostPackages = with pkgs; [
          bash
          coreutils
          curl
          gawk
          git
          gnused
          nodejs
          wget
          lixPackageSets.stable.lix
          attic-client
          lixPackageSets.stable.nix-eval-jobs
          lixPackageSets.stable.nix-fast-build
          jq
          openssh
          nixos-rebuild
        ];
        settings = {
          runner = {
            capacity = 10;
            envs = {
              DOCKER_HOST = "tcp://forgejo-dind.docker.internal:2375";
            };
          };
          container = {
            docker_host = "tcp://127.0.0.1:2376";
            options = "--add-host=forgejo-dind.docker.internal:host-gateway";
          };
        };
      };
    };

    services.ananicy = {
      extraRules = [
        {
          "name" = "forgejo-runner";
          "nice" = 10;
          "sched" = "idle";
          "ioclass" = "idle";
        }
      ];
    };
  };
}
