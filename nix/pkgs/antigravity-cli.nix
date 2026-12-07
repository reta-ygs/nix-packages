{
  lib,
  stdenvNoCC,
  fetchurl,
  makeWrapper,
  autoPatchelfHook,
  versionCheckHook,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "antigravity-cli";
  version = "1.5.25";
  passthru.buildId = "4542227695927296";

  src = fetchurl {
    url = "https://storage.googleapis.com/antigravity-public/antigravity-cli/${finalAttrs.version}-${finalAttrs.passthru.buildId}/linux-x64/cli_linux_x64.tar.gz";
    hash = "sha512-sUrra+hrpBEe0yfhjGt7YkuxfTTb+dcrnjq7d698rxEIpF/m9IB2Tx6VretoS8QRJkK8DOTVp2N6bu907fheCg==";
  };

  sourceRoot = ".";
  dontBuild = true;
  dontStrip = true;
  nativeBuildInputs = [
    makeWrapper
    autoPatchelfHook
  ];

  installPhase = ''
    runHook preInstall
    install -Dm755 antigravity "$out/libexec/antigravity"
    makeWrapper "$out/libexec/antigravity" "$out/bin/agy" \
      --set AGY_CLI_DISABLE_AUTO_UPDATE true
    runHook postInstall
  '';

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;
  versionCheckProgram = "${placeholder "out"}/bin/agy";
  versionCheckProgramArg = "--version";
  preInstallCheck = ''
    export HOME=$(mktemp -d)
  '';
  postInstallCheck = ''
    "$out/bin/agy" --help > help.txt 2>&1
    grep -q -- '--settings' help.txt
    grep -q -- '--mode.*auto' help.txt
    grep -q -- '--prompt-interactive' help.txt
  '';

  meta = {
    description = "Google Antigravity terminal agent";
    homepage = "https://antigravity.google/docs/getting-started?tab=cli";
    license = lib.licenses.unfree;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "agy";
  };
})
