{...}: {
  flake.modules.nixos.magicbox = {pkgs, ...}: {
    # Outside /home/magicbox/data: activation recursively chowns and chmods that
    # tree, which would break the running Postgres container's data directory.
    systemd.tmpfiles.rules = [
      "d /var/lib/romm 0755 root root -"
      "d /var/lib/romm/secrets 0700 root root -"
      "d /var/lib/romm/postgres 0700 70 70 -"
      "d /var/lib/romm/bios 0755 1000 1000 -"
      "d /var/lib/romm/resources 0755 1000 1000 -"
      "d /var/lib/romm/assets 0755 1000 1000 -"
      "d /var/lib/romm/redis 0755 1000 1000 -"
    ];

    # Only RomM and its database use these, so they are generated on the host.
    systemd.services.magicbox-romm-secrets = {
      description = "Generate RomM secrets";
      requiredBy = ["magicbox-romm.service"];
      before = ["magicbox-romm.service"];
      after = ["systemd-tmpfiles-setup.service" "systemd-tmpfiles-resetup.service"];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        ExecStart = pkgs.writeShellScript "magicbox-romm-secrets" ''
          set -euo pipefail
          cd /var/lib/romm/secrets
          for name in db-password auth-secret-key; do
            [ -s "$name" ] && continue
            ${pkgs.openssl}/bin/openssl rand -hex 32 > "$name.tmp"
            # Postgres reads its file as uid 70; the 0700 directory guards the host side.
            chmod 0444 "$name.tmp"
            mv "$name.tmp" "$name"
          done
        '';
      };
    };
  };
}
