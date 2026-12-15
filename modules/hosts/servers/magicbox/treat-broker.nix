{...}: {
  flake.modules.nixos.magicbox = {...}: {
    # Dedicated user for Treat's omp auth-broker / auth-gateway vault so OAuth
    # refresh tokens in /home/nea stay isolated from UID 1000 `magicbox` media
    # containers and `/home/magicbox` activation chmods.
    users.users.nea = {
      isNormalUser = true;
      linger = true;
      extraGroups = ["wheel"];
      openssh.authorizedKeys.keys = [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIM+9gEtoUZS0D6LAu7Jz8WnIRrKNna2zfH6F7QxzaeZa"
      ];
    };

    # Locked-down system user for Grafton's Tailscale SSH quota probe (`usageHost`).
    # Leave `openssh.authorizedKeys` unset so OpenSSH never admits `treatusage`.
    users.users.treatusage = {
      isSystemUser = true;
      group = "treatusage";
      home = "/var/lib/treatusage";
      createHome = true;
      shell = "/usr/local/libexec/treat-usage/usage-shell";
    };
    users.groups.treatusage = {};
    environment.shells = ["/usr/local/libexec/treat-usage/usage-shell"];

    # The one command `usage-shell` runs via sudo (matches `OMP` in `usage-shell`;
    # sudoers escapes `=` and `:`).
    security.sudo.extraRules = [
      {
        users = ["treatusage"];
        runAs = "nea";
        commands = [
          {
            command = ''/usr/bin/env OMP_AUTH_BROKER_URL\=http\://127.0.0.1\:8765 /run/current-system/sw/bin/omp usage --json --redact --no-extensions'';
            options = ["NOPASSWD"];
          }
        ];
      }
    ];

    # Disable Tailscale SSH SFTP and port forwarding, which bypass `usage-shell`.
    systemd.services.tailscaled.environment = {
      TS_SSH_DISABLE_SFTP = "1";
      TS_SSH_DISABLE_FORWARDING = "1";
    };
  };
}