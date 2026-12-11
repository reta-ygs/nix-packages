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
  version = "641.1-93c51b7d26b0b61860d905c26c2e0275cd54f3b7";
  hashes = {
    x86_64-linux = "sha256-ihYuNcO40//Cg5d9glyYawxb7YUzMc76FuQdSy2cU7g=";
    aarch64-linux = "sha256-bB+qk1I2dCsKQiUk/22PFso/rMRa2gv+MCI5DR8xuAg=";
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
