{
  lib,
  buildNpmPackage,
  fetchurl,
  makeBinaryWrapper,
  ripgrep,
  fd,
}:
buildNpmPackage (finalAttrs: {
  pname = "pi-coding-agent";
  version = "1.9.1";

  src = fetchurl {
    url = "https://registry.npmjs.org/@earendil-works/pi-coding-agent/-/pi-coding-agent-${finalAttrs.version}.tgz";
    hash = "sha512-IAzHs+gTRro5W8vYKXeiP2MX6XgfjcTdTO/bflQQRRdlYz5j3cQHAS1wpJne1/kBCOyTxnGMxqmk5DpQHZkmLw==";
  };

  postPatch = ''
    cp ${./pi-coding-agent-package-lock.json} package-lock.json
  '';

  npmDepsHash = "sha256-pnzFiz914LuGXeHJ+LLXdFUTQ6haQkRKeE1gJiT0AP4=";
  npmFlags = [ "--ignore-scripts" ];
  dontNpmBuild = true;

  nativeBuildInputs = [
    makeBinaryWrapper
  ];

  postFixup = ''
    wrapProgram $out/bin/pi \
      --prefix PATH : ${
        lib.makeBinPath [
          ripgrep
          fd
        ]
      } \
      --set-default PI_SKIP_VERSION_CHECK 1
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    export HOME=$(mktemp -d)
    export PI_OFFLINE=1
    test "$($out/bin/pi --version)" = "${finalAttrs.version}"
    $out/bin/pi --help > help.txt
    grep -q -- '--model' help.txt
    runHook postInstallCheck
  '';

  meta = {
    description = "Coding agent CLI with read, bash, edit, write tools and session management";
    homepage = "https://pi.dev/";
    downloadPage = "https://www.npmjs.com/package/@earendil-works/pi-coding-agent";
    changelog = "https://github.com/earendil-works/pi/blob/v${finalAttrs.version}/packages/coding-agent/CHANGELOG.md";
    license = lib.licenses.mit;
    mainProgram = "pi";
  };
})
