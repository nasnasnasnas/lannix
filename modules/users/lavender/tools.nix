{ inputs, ... }: {
  flake.modules.homeManager.lavender-tools-linux =
    { pkgs, ... }:
    let
      agents = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};
    in
    {
      imports = [ inputs._1password-shell-plugins.hmModules.default ];
      programs._1password-shell-plugins = {
        enable = true;
        package = null;
        plugins = [ pkgs.gh ];
      };
      home.packages = with pkgs; [
        wget
        unstable.bun
        unstable.nodejs_24
        rustup
        clang
        nil
        nixd
        powershell
        flyctl
        dua
        zulu25
        btop
        unstable.typst
        unstable.tinymist
        unstable.typstyle
        agents.claude-code
        inputs.self.packages.${pkgs.stdenv.hostPlatform.system}.omp
        agents.opencode2
        agents.junie
        agents.herdr
      ];
    };
  flake.modules.homeManager.lavender-tools-darwin =
    { pkgs, ... }:
    let
      agents = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};
    in
    {
      home.packages = with pkgs; [
        _1password-cli
        unstable.bun
        nil
        nodejs
        jujutsu
        agents.claude-code
        inputs.self.packages.${pkgs.stdenv.hostPlatform.system}.omp
        agents.opencode2
        agents.junie
        agents.herdr
      ];
    };
}
