{
  lib,
  stdenvNoCC,
  fetchurl,
  autoPatchelfHook,
  stdenv,
  versionCheckHook,
}:
let
  version = "0.78.0";
  hashes = {
    x86_64-linux = "sha256-a7rrYWcYczTU+/ic/nvaRY+z+lOR2Egr68lQlVBg6KI=";
    aarch64-linux = "sha256-MMp8J0zxPE5I4+VhXcs3Ey3N9CufNA82044KXWNNdcg=";
    aarch64-darwin = "sha256-jKQ21Y8cLMqzNJBuDN6krRsQsqya4bilcDueB1sDlcY=";
  };
  system = stdenvNoCC.hostPlatform.system;
  target =
    {
      x86_64-linux = "linux-x64";
      aarch64-linux = "linux-arm64";
      aarch64-darwin = "darwin-arm64";
    }
    .${system};
in
stdenvNoCC.mkDerivation {
  pname = "genteam-computer";
  inherit version;

  src = fetchurl {
    url = "https://cdn1.genspark.ai/releases/genteam-computer/${version}/genteam-computer-${target}.gz";
    hash = hashes.${system};
  };

  dontUnpack = true;
  dontBuild = true;
  dontStrip = true;
  dontFixup = stdenvNoCC.hostPlatform.isDarwin;

  nativeBuildInputs = lib.optionals stdenvNoCC.hostPlatform.isLinux [ autoPatchelfHook ];
  buildInputs = lib.optionals stdenvNoCC.hostPlatform.isLinux [ stdenv.cc.cc.lib ];

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/bin"
    gunzip -c "$src" > "$out/bin/genteam-computer"
    chmod 755 "$out/bin/genteam-computer"
    runHook postInstall
  '';

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;
  versionCheckProgramArg = "--version";
  preInstallCheck = ''
    export HOME=$(mktemp -d)
  '';
  postInstallCheck = ''
    "$out/bin/genteam-computer" --help > help.txt
    grep -q 'setup' help.txt
  '';

  meta = {
    description = "GenTeam Computer local agent runner";
    homepage = "https://www.genspark.ai";
    license = lib.licenses.unfree;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = builtins.attrNames hashes;
    mainProgram = "genteam-computer";
  };
}
