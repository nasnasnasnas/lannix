{ inputs, ... }: {
  flake.modules.nixos.nea-desktop =
    { pkgs, lib, ... }:
    {
      imports = [ inputs.self.modules.nixos.tern ];

      # System-mode Tern remote sessions: the unit `sudo tern remote install`
      # writes, owned by NixOS instead. Its policy (access.toml) and host key
      # stay in root-owned /etc/tern, outside NixOS's control.
      # Diagnose with: sudo tern remote doctor --host
      systemd.services.tern-remote = {
        description = "Tern remote sessions";
        documentation = [ "https://stencil.so" ];
        after = [
          "network-online.target"
          "tailscaled.service"
        ];
        wants = [ "network-online.target" ];
        wantedBy = [ "multi-user.target" ];
        startLimitIntervalSec = 60;
        startLimitBurst = 10;
        serviceConfig = {
          Type = "exec";
          ExecStart = "${lib.getExe pkgs.tern} remote serve --state-dir /etc/tern";
          Restart = "on-failure";
          RestartSec = 2;
          RestartPreventExitStatus = 2;
          # Logins need root: setuid, PAM sessions and utmp.
          User = "root";
          # Users' session daemons outlive the service, as tmux outlives sshd.
          KillMode = "process";
          TimeoutStopSec = 10;
          UMask = "0022";
          SyslogIdentifier = "tern-remote";
        };
      };

      # The installer's /etc/pam.d/tern includes password-auth, which NixOS
      # lacks, so account checks fail. Tern never calls pam_authenticate;
      # like sshd, it needs account checks and a systemd user session.
      security.pam.services.tern.startSession = true;
    };
}
