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
    '';
  };
  contents = pkgs.appimageTools.extract app;
  desktop = "com.nousresearch.hermes-bundled.desktop";
in
pkgs.appimageTools.wrapAppImage {
  inherit (app) pname version;
  src = contents;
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
