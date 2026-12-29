{
  lib,
  buildNpmPackage,
  fetchurl,
}:
buildNpmPackage (finalAttrs: {
  pname = "genspark-cli";
  version = "1.16.11";

  src = fetchurl {
    url = "https://registry.npmjs.org/@genspark/cli/-/cli-${finalAttrs.version}.tgz";
    hash = "sha512-uBCFBjIRvggIewsIyk8SQK+xYcGo3qmaDSmEJo0S70El4PwIxrmbrXZvx6YZqys+bHdCDYodbuGLv1mrfRmrJw==";
  };

  postPatch = ''
    cp ${./genspark-cli-package-lock.json} package-lock.json
  '';

  npmDepsHash = "sha256-oyWfGlO0qtlQwVVx/3miCzVfU41mZ7YRZ2Bb0CMBts0=";
  npmFlags = [ "--ignore-scripts" ];
  dontNpmBuild = true;

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    export HOME=$(mktemp -d)
    for command in gsk genspark; do
      test "$($out/bin/$command --version)" = "${finalAttrs.version}"
      $out/bin/$command --help > help.txt
      grep -q 'login' help.txt
    done
    runHook postInstallCheck
  '';

  meta = {
    description = "Command-line interface for the Genspark AI platform";
    homepage = "https://www.npmjs.com/package/@genspark/cli";
    license = lib.licenses.mit;
    mainProgram = "gsk";
  };
})
