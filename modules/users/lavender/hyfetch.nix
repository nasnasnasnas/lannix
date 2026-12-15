{ ... }: {
  flake.modules.homeManager.lavender-fetch = {
    programs.fastfetch.enable = true;
    programs.hyfetch = {
      enable = true;
      settings = {
        preset = "plural";
        color_align = {
          mode = "horizontal";
        };
        mode = "rgb";
        backend = "fastfetch";
        pride_month_disable = false;
      };
    };
  };
}
