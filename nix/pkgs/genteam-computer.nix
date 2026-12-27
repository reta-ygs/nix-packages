{
  lib,
  stdenvNoCC,
  fetchurl,
  autoPatchelfHook,
  stdenv,
  versionCheckHook,
}:
let
  version = "1.11.0";
  hashes = {
    x86_64-linux = "sha256-pLd61X8aQq6Y/SMHhWFrHBtPO+VI7qj/6FQo+XdEezA=";
    aarch64-linux = "sha256-i7zwxAMzc9RR4sJz8UbRQHmWUn9KzCwZM4ypdRuw8uI=";
    aarch64-darwin = "sha256-hWD6niZIBrWnM9f5Jyv/8Ns85F9QOvLb0xhPjJvhAP4=";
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
