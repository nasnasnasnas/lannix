{...}: {
  flake.modules.nixos.lilac = {
    programs.dconf.enable = true;

    # Keep FFTW/LSP from cache.nixos.org (they already runtime-dispatch AVX2/AVX-512).
    # Build EasyEffects and zita-convolver for x86-64-v3 via cc-wrapper flags.
    nixpkgs.overlays = [
      (_: prev: let
        v3Stdenv = prev.stdenvAdapters.withCFlags ["-march=x86-64-v3"] prev.stdenv;
      in {
        easyeffects = prev.easyeffects.override {
          stdenv = v3Stdenv;
          zita-convolver = prev.zita-convolver.override {
            stdenv = v3Stdenv;
          };
        };
      })
    ];

    home-manager.users.lavender = {config, pkgs, ...}: let
      converter = pkgs.fetchFromGitHub {
        owner = "antoinecellerier";
        repo = "speaker-tuning-to-easyeffects";
        rev = "fdd3aceafd469907c6c7103aae46c3e732f3aa70";
        hash = "sha256-mzGd6tPUtdX32m2zoyHdn8wa7q0G7IqPBEwQsITFoCU=";
      };
      # Framework 13 Pro ALC285 (F111:000F), from upstream device report #73.
      tuningXml = pkgs.fetchurl {
        url = "https://github.com/user-attachments/files/31421115/DEV_0285_SUBSYS_F111000F_PCI_SUBSYS_000FF111.xml";
        hash = "sha256-MMnDj+Iawy5XhcXvzuDSD36wz9YnHVnHIUlt5zX5sAg=";
      };
      tuning = pkgs.runCommand "framework-13-pro-easyeffects-tuning" {
        nativeBuildInputs = [(pkgs.python3.withPackages (ps: [ps.numpy ps.scipy]))];
      } ''
        python3 ${converter}/dolby_to_easyeffects.py ${tuningXml} \
          --output-dir "$out/output" --irs-dir "$out/irs" \
          --no-reload --skip-ee-check --skip-closing
        test -s "$out/output/Dolby-Balanced.json"
      '';
      sink = "alsa_output.pci-0000_00_1f.3.analog-stereo";
      speakerRoute = (pkgs.formats.json {}).generate "framework-13-pro-speakers.json" {
        device = sink;
        device-description = "Built-in Audio Analog Stereo";
        device-profile = "Speakers";
        preset-name = "Dolby-Balanced";
      };
    in {
      services.easyeffects = {
        enable = true;
        # Do not force a preset at startup: the active output route selects it.
        extraPresets.Nothing.output = {
          blocklist = [];
          plugins_order = [];
        };
        settings.Window = {
          outputAutoloadingFallbackPreset = "Nothing";
          outputAutoloadingUsesFallback = true;
        };
      };

      xdg.dataFile = {
        "easyeffects/output" = {
          source = "${tuning}/output";
          recursive = true;
        };
        "easyeffects/irs" = {
          source = "${tuning}/irs";
          recursive = true;
        };
        "easyeffects/autoload/output/${sink}:Speakers.json".source = speakerRoute;
      };

      systemd.user.services.easyeffects.Unit.X-Restart-Triggers = [
        tuning
        speakerRoute
        config.xdg.dataFile."easyeffects/output/Nothing.json".source
      ];
    };
  };
}
