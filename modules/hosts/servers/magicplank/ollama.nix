{inputs, ...}: {
  flake.modules.nixos.magicplank = {pkgs, ...}: let
    unstable = pkgs.unstable;
    # llama.cpp b13665 (ollama 0.40.26) builds Vulkan shaderc from source via
    # FetchContent, but nixpkgs' ollama derivation only pre-stages llama.cpp,
    # so the sandbox build tries to download shaderc and fails. Stage the
    # pinned shaderc/glslang/SPIRV-Tools/SPIRV-Headers archives listed in
    # llama.cpp's ggml/src/ggml-vulkan/cmake/shaderc/sources.json and point
    # the build at them.
    shadercSources = unstable.runCommand "llama-cpp-shaderc-sources" {} ''
      unpack() {
        mkdir -p "$2"
        tar -xzf "$1" --strip-components=1 -C "$2"
      }
      unpack ${unstable.fetchurl {
        url = "https://codeload.github.com/google/shaderc/tar.gz/b64fd42c4a2a9d501c47aca5d3571f7673a5e9cc";
        hash = "sha256-sPc8L1DfXyTnj65tBPHpUTHGXqPqE/2JmKMXpdYypR8=";
      }} "$out"
      unpack ${unstable.fetchurl {
        url = "https://codeload.github.com/KhronosGroup/glslang/tar.gz/e1b562a8bed273a02f30b59b66a5d499793cede5";
        hash = "sha256-kHF0okcTxiAsFG8WS/gXg/H7x5yMuCGjDxjxWeuYAxI=";
      }} "$out/third_party/glslang"
      unpack ${unstable.fetchurl {
        url = "https://codeload.github.com/KhronosGroup/SPIRV-Tools/tar.gz/ef96ed763b43b59b33b31b362f09a02b729fa1c9";
        hash = "sha256-gsYhRgg/1VhzWjFxz5fPxHkDyn02hILof5S9RIg8DwA=";
      }} "$out/third_party/spirv-tools"
      unpack ${unstable.fetchurl {
        url = "https://codeload.github.com/KhronosGroup/SPIRV-Headers/tar.gz/04fd3caa1e8267e4d95c806cad901181728e1006";
        hash = "sha256-OS9IAUCarZxPG3d0XxeZUv1iZOTIvQ/BvEXfpoB79tA=";
      }} "$out/third_party/spirv-headers"
    '';
    ollama-vulkan = unstable.ollama-vulkan.overrideAttrs (old: {
      nativeBuildInputs = (old.nativeBuildInputs or []) ++ [unstable.python3];
      preBuild =
        pkgs.lib.replaceStrings
        [''-DFETCHCONTENT_SOURCE_DIR_LLAMA_CPP="$TMPDIR/llama-cpp-src"'']
        [''-DFETCHCONTENT_SOURCE_DIR_LLAMA_CPP="$TMPDIR/llama-cpp-src" -DGGML_VULKAN_SHADERC_SOURCE_DIR="${shadercSources}"'']
        old.preBuild;
    });
  in {
    services.ollama.enable = true;
    services.ollama.package = ollama-vulkan;
    services.ollama.host = "0.0.0.0";
    services.ollama.loadModels = [
      "gemma4:e2b-it-qat"
      "gemma4:e4b-it-qat"
      "gemma4:12b-it-qat"
    ];
    services.ollama.environmentVariables = {
      OLLAMA_JINA = "true";
    };
    networking.firewall.allowedTCPPorts = [11434];
  };
}
