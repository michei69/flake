{ lib, stdenvNoCC, fetchurl }:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "graymatter";
  version = "0.21.0";

  src = fetchurl {
    url = "https://github.com/angelnicolasc/graymatter/releases/download/v${finalAttrs.version}/graymatter_${finalAttrs.version}_linux_amd64.tar.gz";
    hash = "sha256-OHEoQgcI7P8dNN70tThRy+YBFOP3uuV0EDlS2P4bh9g=";
  };

  sourceRoot = ".";
  dontBuild = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 graymatter $out/bin/graymatter
    runHook postInstall
  '';

  meta = {
    description = "Persistent memory for AI agents";
    homepage = "https://github.com/angelnicolasc/graymatter";
    license = lib.licenses.mit;
    mainProgram = "graymatter";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
