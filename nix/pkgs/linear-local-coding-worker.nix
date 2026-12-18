{
  lib,
  stdenvNoCC,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
  stdenv,
  versionCheckHook,
}:
let
  version = "899.1-e23f33449e62f02d9647b71f7b73cf550043ba4e";
  hashes = {
    x86_64-linux = "sha256-k1+Nj1hrHEkqLJ80JVl1FmxCEU40CTF+qFiHikk88Aw=";
    aarch64-linux = "sha256-OltMvWv1wOerJf7wOoWWlL0JUJg9P2fnlceE78fmoaY=";
  };
  system = stdenvNoCC.hostPlatform.system;
  target =
    {
      x86_64-linux = "linux-x64";
      aarch64-linux = "linux-arm64";
    }
    .${system};
in
stdenvNoCC.mkDerivation {
  pname = "linear-local-coding-worker";
  inherit version;

  src = fetchurl {
    url = "https://releases.linear.app/local-coding-worker/releases/${version}/linear-local-coding-worker-${target}.tar.gz";
    hash = hashes.${system};
  };

  sourceRoot = "linear-coding-worker";
  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
  ];
  buildInputs = [ stdenv.cc.cc.lib ];

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/libexec/linear-local-coding-worker" "$out/bin"
    install -m755 linear-local-coding-worker "$out/libexec/linear-local-coding-worker/linear-local-coding-worker"
    makeWrapper "$out/libexec/linear-local-coding-worker/linear-local-coding-worker" "$out/bin/linear-local-coding-worker" \
      --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath [ stdenv.cc.cc.lib ]}"
    runHook postInstall
  '';

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;
  versionCheckProgramArg = "--version";
  preInstallCheck = ''
    export HOME=$(mktemp -d)
  '';
  postInstallCheck = ''
    "$out/bin/linear-local-coding-worker" --help > help.txt
    grep -q 'start' help.txt
    grep -q 'workspaces login' help.txt
  '';

  meta = {
    description = "Linear local coding worker";
    homepage = "https://linear.app";
    license = lib.licenses.unfree;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = builtins.attrNames hashes;
    mainProgram = "linear-local-coding-worker";
  };
}
