{
  lib,
  buildNpmPackage,
  fetchurl,
}:
buildNpmPackage (finalAttrs: {
  pname = "genspark-cli";
  version = "1.16.12";

  src = fetchurl {
    url = "https://registry.npmjs.org/@genspark/cli/-/cli-${finalAttrs.version}.tgz";
    hash = "sha512-/7Ms6apJMr2+EIJrtrIY/VL+5dbCopo9drMB2hTUOyGiiNGXnsfgPVxUcfkYkQa86UcV6XfXWG1S91zsaQFj6g==";
  };

  postPatch = ''
    cp ${./genspark-cli-package-lock.json} package-lock.json
  '';

  npmDepsHash = "sha256-n6iI5VP9InLPafgDmv55sOF5WWBeA+2RYsGVy42o5ZU=";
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
