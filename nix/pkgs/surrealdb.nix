{
  lib,
  stdenvNoCC,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  versionCheckHook,
}:
let
  version = "4.0.2";
  hashes = {
    x86_64-linux = "sha256-5o1TpVaiq2z9uiqRyu/JkU3p1PhRr5aaI07L04DHf4w=";
    aarch64-linux = "sha256-2wjM/WTxCPYkAxWKzpDL53mVDAsooQx/5UxtzUbs9nU=";
  };
  system = stdenvNoCC.hostPlatform.system;
  target =
    {
      x86_64-linux = "linux-amd64";
      aarch64-linux = "linux-arm64";
    }
    .${system};
in
stdenvNoCC.mkDerivation {
  pname = "surrealdb";
  inherit version;

  src = fetchurl {
    url = "https://github.com/surrealdb/surrealdb/releases/download/v${version}/surreal-v${version}.${target}.tgz";
    hash = hashes.${system};
  };

  sourceRoot = ".";
  nativeBuildInputs = [ autoPatchelfHook ];
  buildInputs = [ stdenv.cc.cc.lib ];
  dontBuild = true;
  dontStrip = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 surreal "$out/bin/surreal"
    runHook postInstall
  '';

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;
  versionCheckProgramArg = "version";
  preInstallCheck = ''
    export HOME=$(mktemp -d)
  '';
  postInstallCheck = ''
    "$out/bin/surreal" --help > /dev/null
  '';

  meta = {
    description = "Scalable, distributed, collaborative, document-graph database";
    homepage = "https://surrealdb.com";
    license = lib.licenses.bsl11;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = builtins.attrNames hashes;
    mainProgram = "surreal";
  };
}
