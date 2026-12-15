{...}: {
  flake.modules.nixos.lilac = {pkgs, ...}: {
    environment.systemPackages = with pkgs; [
      # Add your system packages here
      ddcutil

      # intel core ultra 3
      unstable.linuxPackages_latest.turbostat
      unstable.linuxPackages_latest.cpupower
      unstable.intel-gpu-tools

      # COSMIC used to install these. Still used here, so they are explicit now.
      playerctl # niri.kdl XF86AudioPlay/Next/Prev
      alsa-utils # alsamixer
      xdg-user-dirs # xdg-user-dirs-update, xdg-user-dir
      glib # gsettings/gio, called by Noctalia at runtime
      adwaita-icon-theme # fallback cursor theme above; greeter runs outside the user profile
    ];
  };
}
