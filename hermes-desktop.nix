{ pkgs }:
let
  # Pin the bundled build behind https://hermesagent.com/download/linux.
  # The redirect itself changes between releases.
  app = {
    pname = "hermes-desktop";
    version = "1.0.7";
    src = pkgs.fetchurl {
      url = "https://hermes-assets.nousresearch.com/releases/tag/rc.1-v${app.version}/HermesBundled-${app.version}-linux-x86_64.AppImage";
      hash = "sha256-HP8M98t+RycNWVTsGOjRMIavpFekHJuxrGsZjX8pHyk=";
    };
  };
  contents = pkgs.appimageTools.extract app;
  desktop = "com.nousresearch.hermes-bundled.desktop";
in
pkgs.appimageTools.wrapType2 (
  app
  // {
    extraInstallCommands = ''
      install -Dm444 "${contents}/Hermes Agent.png" "$out/share/pixmaps/hermes-desktop.png"
      install -Dm644 "${contents}/${desktop}" "$out/share/applications/${desktop}"
      substituteInPlace "$out/share/applications/${desktop}" \
        --replace-fail 'Name=Hermes Agent' 'Name=Hermes Desktop' \
        --replace-fail 'Exec=AppRun' 'Exec=hermes-desktop' \
        --replace-fail 'Icon=Hermes Agent' 'Icon=hermes-desktop'
    '';
    meta = {
      description = "Desktop client with bundled Hermes Agent";
      homepage = "https://hermesagent.com/";
      platforms = [ "x86_64-linux" ];
      mainProgram = app.pname;
    };
  }
)
