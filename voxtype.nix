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
  # Nixpkgs builds onig_sys against system Oniguruma. Add it to the Rust
  # build, retaining upstream's wrapper and runtime dependencies.
  unwrapped = voxtype.voxtype-onnx-unwrapped.overrideAttrs (old: {
    buildInputs = old.buildInputs ++ [ pkgs.oniguruma ];
  });
  package = voxtype.onnx.overrideAttrs { paths = [ unwrapped ]; };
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
    systemd.user.services.voxtype.Service.Environment = [
      "VOXTYPE_GGUF_WORKER=${worker}/bin/voxtype-gguf-worker"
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
