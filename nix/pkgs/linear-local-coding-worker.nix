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
  version = "826.1-2c2e79efd00d7219a2a222c27bf37c30fbb9a7a4";
  hashes = {
    x86_64-linux = "sha256-LUxUptra8uw9D8QVP0HmglcISUjgN7/AwLhfcne7IRg=";
    aarch64-linux = "sha256-4BTYYOu85hKG9lP+5QHNukrLjaXHvqMFa2HHDTwX4SQ=";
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
