{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
}:
let
  manifest = builtins.fromJSON (builtins.readFile ./pi-roam-manifest.json);
  inherit (manifest) pieces;
  platform = if stdenv.hostPlatform.isAarch64 then "linux-arm64" else "linux-x64";
  archive =
    piece:
    fetchurl {
      url = "https://dl.earendil.com/pi-roam/stable/files/${piece.file}";
      sha256 = piece.sha256;
    };
in
stdenv.mkDerivation {
  pname = "pi-roam";
  version = manifest.build;
  dontUnpack = true;
  dontBuild = true;
  dontStrip = true;
  dontPatchELF = true;
  dontAutoPatchelf = true;
  postFixup = ''
    autoPatchelf "$out/node"
  '';
  nativeBuildInputs = [ autoPatchelfHook ];
  buildInputs = [ stdenv.cc.cc.lib ];

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/node" "$out/pi-env"
    tar -xzf ${archive pieces.pi-roam} -C "$out"
    tar -xzf ${archive pieces.node.${platform}} -C "$out/node"
    ${lib.concatMapStringsSep "\n" (piece: ''
      tar -xzf ${archive piece} -C "$out/pi-env"
    '') (builtins.attrValues pieces.piEnv)}
    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    export HOME=$(mktemp -d)
    test "$("$out/node/bin/node" --version)" = ${lib.escapeShellArg manifest.node}
    "$out/node/bin/esbuild" --version
    "$out/pi-env/pi-env-${platform}/pi-env" --version
    "$out/bin/pi-roam" paths --json > paths.json
    runHook postInstallCheck
  '';

  meta = {
    description = "Pi Roam server and command-line tools";
    homepage = "https://pi.dev/roam";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" "aarch64-linux" ];
    mainProgram = "pi-roam";
  };
}
