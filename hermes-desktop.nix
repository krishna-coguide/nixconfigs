{ pkgs }:
let
  # Keep the existing Desktop identity and settings, but package only the remote client.
  app = {
    pname = "hermes-desktop";
    version = "1.0.7";
    src = pkgs.fetchurl {
      url = "https://hermes-assets.nousresearch.com/releases/tag/rc.1-v${app.version}/HermesBundled-${app.version}-linux-x86_64.AppImage";
      hash = "sha256-HP8M98t+RycNWVTsGOjRMIavpFekHJuxrGsZjX8pHyk=";
    };
    postExtract = ''
      cd "$out/resources"
      rm -r agent-payload
      ${pkgs.jq}/bin/jq 'del(.runtime, .bundleEnv) | .payload = "light" | .updateMechanism = "external"' \
        install-stamp.json > stamp.tmp
      mv stamp.tmp install-stamp.json

      # Electron also compiles the variant into its main process. Fail on upstream drift.
      main=$(grep -lF 'payload:"bundled"' app.asar.unpacked/dist/electron-chunk-*.mjs)
      substituteInPlace "$main" \
        --replace-fail 'payload:"bundled"' 'payload:"light"' \
        --replace-fail 'updateMechanism:"electron-updater"' 'updateMechanism:"external"' \
        --replace-fail 'light:!1,displayName:"Hermes Agent"' 'light:!0,displayName:"Hermes Agent"'
    '';
  };
  contents = pkgs.appimageTools.extract app;
  desktop = "com.nousresearch.hermes-bundled.desktop";
in
pkgs.appimageTools.wrapAppImage {
  inherit (app) pname version;
  src = contents;
  profile = ''
    # Keep private gateway trust local to Desktop (Chromium NSS and Node).
    export XDG_DATA_HOME="$HOME/.local/share/hermes-desktop"
    if [ -r "$HOME/.config/hermes-desktop/ca.crt" ]; then
      export NODE_EXTRA_CA_CERTS="$HOME/.config/hermes-desktop/ca.crt"
    fi
    if [ -n "$WAYLAND_DISPLAY" ]; then
      set -- --ozone-platform=wayland --disable-features=Vulkan "$@"
    fi
  '';
  extraInstallCommands = ''
    install -Dm444 "${contents}/Hermes Agent.png" "$out/share/pixmaps/hermes-desktop.png"
    install -Dm644 "${contents}/${desktop}" "$out/share/applications/${desktop}"
    substituteInPlace "$out/share/applications/${desktop}" \
      --replace-fail 'Name=Hermes Agent' 'Name=Hermes Desktop' \
      --replace-fail 'Exec=AppRun' 'Exec=hermes-desktop' \
      --replace-fail 'Icon=Hermes Agent' 'Icon=hermes-desktop'
  '';
  meta = {
    description = "Remote-only Hermes Desktop client";
    homepage = "https://hermesagent.com/";
    platforms = [ "x86_64-linux" ];
    mainProgram = app.pname;
  };
}
