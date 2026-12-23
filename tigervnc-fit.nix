{ pkgs }:

# The native viewer only supports server-side resizing. Build the Java
# viewer from the same pinned release for local, aspect-preserving scaling.
pkgs.stdenvNoCC.mkDerivation {
  pname = "tigervnc-fit";
  inherit (pkgs.tigervnc) src version;
  nativeBuildInputs = [ pkgs.jdk pkgs.makeWrapper ];

  buildPhase = ''
    runHook preBuild
    cd java
    viewer=com/tigervnc/vncviewer
    javac -d classes $(find com -name '*.java')
    cp "$viewer"/*.{png,ico} classes/"$viewer"/
    substitute "$viewer/timestamp.in" classes/"$viewer/timestamp" \
      --replace-fail @VERSION@ "$version" --replace-fail @BUILD@ NixOS \
      --replace-fail @JAVA_DATE@ "$(date -u -d @$SOURCE_DATE_EPOCH +%F)" \
      --replace-fail @JAVA_TIME@ "$(date -u -d @$SOURCE_DATE_EPOCH +%T)"
    jar cfm VncViewer.jar "$viewer/MANIFEST.MF" -C classes .
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    install -Dm644 VncViewer.jar "$out/share/VncViewer.jar"
    makeWrapper ${pkgs.jdk}/bin/java "$out/bin/tigervnc-fit" \
      --add-flags "-jar $out/share/VncViewer.jar -RemoteResize=0 -ScalingFactor=FixedRatio"
    runHook postInstall
  '';
}
