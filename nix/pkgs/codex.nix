{
  lib,
  stdenvNoCC,
  fetchurl,
  versionCheckHook,
}:
let
  version = "0.179.0";
  hashes = {
    x86_64-linux = "sha256-QVvdEVKZm21Uw2mG+48Lb88O1t/R/eq28xNyc88es88=";
    aarch64-linux = "sha256-LgMSSnO9BeMy/KHYK+zNzcBYkOw2KfupGapARL7H0Xk=";
  };
  system = stdenvNoCC.hostPlatform.system;
  target =
    {
      x86_64-linux = "x86_64-unknown-linux-musl";
      aarch64-linux = "aarch64-unknown-linux-musl";
    }
    .${system};
in
stdenvNoCC.mkDerivation {
  pname = "codex";
  inherit version;

  src = fetchurl {
    url = "https://github.com/openai/codex/releases/download/rust-v${version}/codex-package-${target}.tar.gz";
    hash = hashes.${system};
  };

  sourceRoot = ".";
  dontBuild = true;
  dontFixup = true;

  installPhase = ''
    runHook preInstall
    mkdir -p "$out"
    cp -a bin codex-package.json codex-path codex-resources "$out/"
    runHook postInstall
  '';

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;
  versionCheckProgramArg = "--version";
  preInstallCheck = ''
    export HOME=$(mktemp -d)
  '';
  postInstallCheck = ''
    "$out/bin/codex" --help > /dev/null
    test -f "$out/codex-package.json"
  '';

  meta = {
    description = "Lightweight coding agent that runs in your terminal";
    homepage = "https://github.com/openai/codex";
    license = lib.licenses.asl20;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = builtins.attrNames hashes;
    mainProgram = "codex";
  };
}
