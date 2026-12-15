{ inputs, ... }: {
  flake.modules.nixos.magicplank = { pkgs, ... }: {
    services.onepassword-secrets = {
      enable = true;
      secrets = {
        forgejoRunnerToken = {
          path = "/var/lib/opnix/secrets/forgejo-runner/token";
          reference = "op://Secrets/magicplank Forgejo Runner Token/credential";
          mode = "0640";
        };
      };
    };

    virtualisation.arion.projects."forgejo-dind".settings.services."forgejo-dind".service = {
      restart = "unless-stopped";
      container_name = "forgejo-dind";
      image = "docker:dind";
      privileged = true;
      command = [
        "dockerd"
        "-H"
        "tcp://0.0.0.0:2375"
        "--tls=false"
      ];
      ports = [ "127.0.0.1:2376:2375" ];
    };

    services.forgejo-runner = {
      instances.forgejo = {
        enable = true;
        settings.server.connections.default.uuid = "f7bc9d3c-de41-4225-8047-bbdcb7736b4b";
        secrets.server.connections.default.token_url = "/var/lib/opnix/secrets/forgejo-runner/token";
        url = "https://git.szpunar.cloud/";
        labels = [
          "node-22:docker://node:22-bookworm"
          "nixos-latest:docker://nixos/nix"
          "bun-latest:docker://oven/bun:latest"
          "debian-latest:docker://debian:latest"
          "ubuntu-latest:docker://ubuntu:latest"
          "rust-latest:docker://rust:latest"
          "native:host"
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
