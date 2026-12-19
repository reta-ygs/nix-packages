{
  lib,
  stdenvNoCC,
  fetchurl,
  versionCheckHook,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "aperture-cli";
  version = "0.1.5";

  src = fetchurl {
    url = "https://github.com/tailscale/aperture-cli/releases/download/v${finalAttrs.version}/aperture-cli_linux_amd64.tar.gz";
    hash = "sha256-M+hrY85bahhhKrcEclMblI8o2JV8MjRAHgGkC7nlB7g=";
  };

  sourceRoot = ".";
  dontBuild = true;
  dontStrip = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 aperture "$out/bin/aperture"
    runHook postInstall
  '';

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;
  versionCheckProgramArg = "--version";
  preInstallCheck = ''
    export HOME=$(mktemp -d)
  '';
  postInstallCheck = ''
    "$out/bin/aperture" --help > /dev/null
  '';

  meta = {
    description = "An agentic coding launcher for Aperture";
    homepage = "https://github.com/tailscale/aperture-cli";
    license = lib.licenses.bsd3;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "aperture";
  };
})
