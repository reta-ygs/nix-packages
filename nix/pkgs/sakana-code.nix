{
  lib,
  stdenvNoCC,
  fetchurl,
  makeWrapper,
  versionCheckHook,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "sakana-code";
  version = "0.2.1";

  src = fetchurl {
    url = "https://dl.code.sakana.ai/cli/v1/linux-x86_64/${finalAttrs.version}/sakana.tar.gz";
    hash = "sha256-gQMNRTqd1+sAt6c3tUlWWQ8eKlCk5ZHI/AaWro1C5iE=";
  };

  sourceRoot = ".";
  dontBuild = true;
  dontStrip = true;
  nativeBuildInputs = [ makeWrapper ];

  installPhase = ''
    runHook preInstall
    install -Dm755 sakana "$out/bin/sakana"
    wrapProgram "$out/bin/sakana" --set SAKANA_DISABLE_AUTOUPDATE 1
    runHook postInstall
  '';

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;
  preInstallCheck = ''
    export HOME=$(mktemp -d)
    export SAKANA_HOME="$HOME/.sakana"
  '';
  postInstallCheck = ''
    "$out/bin/sakana" --help > /dev/null
  '';

  meta = {
    description = "Sakana AI coding agent CLI";
    homepage = "https://sakana.ai/code/";
    license = lib.licenses.asl20;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "sakana";
  };
})
