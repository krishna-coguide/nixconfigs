# Voxtype 1.3.2's transcribe.cpp 0.2.3 cannot load Cohere 2 Nano. Update
# only the isolated CPU worker. Drop this override once upstream catches up.
{ pkgs, worker }:
let
  inherit (pkgs) lib;
  version = "0.6.0";
  # Keep the rest of the workspace lock intact, including its git sources.
  packages = lib.splitString "[[package]]\n" (builtins.readFile "${worker.src}/Cargo.lock");
  update =
    entry:
    if lib.hasPrefix ''name = "transcribe-cpp"'' entry then
      ''
        name = "transcribe-cpp"
        version = "${version}"
        source = "registry+https://github.com/rust-lang/crates.io-index"
        checksum = "ed958c9cb5e615db6d234747d45c02d20dafd7f61a67a89fde9c4cba4523ebba"
        dependencies = [
         "log",
         "thiserror 2.0.17",
          "transcribe-cpp-sys",
         "transcribe-cpp-types",
        ]

      ''
    else if lib.hasPrefix ''name = "transcribe-cpp-sys"'' entry then
      ''
        name = "transcribe-cpp-sys"
        version = "${version}"
        source = "registry+https://github.com/rust-lang/crates.io-index"
        checksum = "7f20aca77f01e07a7080ee850286b03518e65514b7478348287d2c7a7c69473e"
        dependencies = [
         "cmake",
         "serde_json",
        ]

        [[package]]
        name = "transcribe-cpp-types"
        version = "${version}"
        source = "registry+https://github.com/rust-lang/crates.io-index"
        checksum = "7e7f97482b15eaef61f3233de7ddbf6b0fcef437e87df2f714408c4b79112d91"

      ''
    else
      entry;
  lock = lib.concatMapStringsSep "[[package]]\n" update packages;
in
worker.overrideAttrs (old: {
  cargoDeps = pkgs.rustPlatform.importCargoLock {
    lockFileContents = lock;
    outputHashes."openvino-sys-0.11.0" = "sha256-nQWeHNdLlRk+owh3B6VpArAG2dr66HeBI2RHfDhyvvU=";
  };
  postPatch = (old.postPatch or "") + ''
    substituteInPlace crates/gguf-worker/Cargo.toml --replace-fail '"=0.2.3"' '"=${version}"'
    cp ${pkgs.writeText "Cargo.lock" lock} Cargo.lock
  '';
})
