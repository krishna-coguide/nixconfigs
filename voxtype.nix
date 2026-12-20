# Laptop-only local push-to-talk dictation. Keep the speech model out of
# the daemon's address space and release it after each recording.
{
  inputs,
  lib,
  pkgs,
  ...
}:
let
  voxtype = inputs.voxtype.packages.${pkgs.stdenv.hostPlatform.system};
  worker = import ./voxtype-worker.nix {
    inherit pkgs;
    worker = voxtype.gguf-worker;
  };
  # The base package supports Cohere GGUF without pulling in ONNX Runtime.
  # Nixpkgs links the Rust crates against system libraries. Avoid full LTO
  # across the auxiliary binaries to keep laptop build memory bounded.
  unwrapped = voxtype.voxtype-unwrapped.overrideAttrs (old: {
    buildInputs = old.buildInputs ++ [
      pkgs.oniguruma
      pkgs.sqlite
    ];
    CARGO_PROFILE_RELEASE_LTO = "false";
    CARGO_PROFILE_RELEASE_CODEGEN_UNITS = "16";
    postInstall = old.postInstall + ''
      ln -sfn ${worker}/bin/voxtype-gguf-worker "$out/bin/voxtype-gguf-worker"
    '';
  });
  package = voxtype.default.overrideAttrs { paths = [ unwrapped ]; };
  revision = "e964315c3683c5c767418452ccce0819f455ac11";
  model = pkgs.fetchurl {
    url = "https://huggingface.co/handy-computer/cohere-transcribe-2.0-nano-gguf/resolve/${revision}/cohere-transcribe-2.0-nano-Q8_0.gguf";
    hash = "sha256-KvsWvOA+dfLCWu/D28Dquoc0qYpt2zu6UBR9a2/LzYk=";
  };
in
{
  home-manager.users.dev = {
    imports = [
      inputs.voxtype.homeManagerModules.default
      # The CLI supports Cohere but the upstream module's enum predates it.
      { options.programs.voxtype.engine = lib.mkOption { type = lib.types.enum [ "cohere" ]; }; }
    ];
    programs.voxtype = {
      enable = true;
      inherit package;
      engine = "cohere";
      model.path = model;
      service.enable = true;
      settings = {
        hotkey.enabled = false; # hyprland.lua binds the Copilot key.
        osd.enabled = false;
        cohere = {
          language = "en";
          gguf_backend = "cpu";
          threads = 2;
          on_demand_loading = true;
        };
      };
    };
  };
}
