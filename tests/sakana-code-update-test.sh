#!/usr/bin/env bash
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
PACKAGE="$WORK/sakana-code.nix"
export REAL_NIX
REAL_NIX=$(command -v nix)
export MOCK_VERSION MOCK_DIGEST MOCK_HASH MOCK_ASSET_CALLS="$WORK/asset-calls"

mkdir "$WORK/bin"
cat >"$WORK/bin/curl" <<'SH'
#!/usr/bin/env bash
set -euo pipefail
[ "$1" = -fsSL ] && [ "$#" -eq 2 ]
case "$2" in
  https://dl.code.sakana.ai/cli/feeds/stable) printf '%s\n' "$MOCK_VERSION" ;;
  "https://dl.code.sakana.ai/cli/v1/linux-x86_64/$MOCK_VERSION/sakana.tar.gz.sha256")
    printf '%s\n' "$MOCK_DIGEST" ;;
  *) exit 1 ;;
esac
SH
cat >"$WORK/bin/nix" <<'SH'
#!/usr/bin/env bash
set -euo pipefail
if [ "$1" = hash ]; then
  exec "$REAL_NIX" "$@"
fi
[ "$*" = "store prefetch-file --json https://dl.code.sakana.ai/cli/v1/linux-x86_64/$MOCK_VERSION/sakana.tar.gz" ]
printf '%s\n' "$4" >>"$MOCK_ASSET_CALLS"
jq -nc --arg hash "$MOCK_HASH" '{hash: $hash}'
SH
chmod +x "$WORK/bin/curl" "$WORK/bin/nix"

reset_case() {
  sed -E 's/^  version = "[^"]+";$/  version = "1.2.3";/' \
    "$ROOT/nix/pkgs/sakana-code.nix" >"$PACKAGE"
  cp "$PACKAGE" "$WORK/before"
  MOCK_VERSION=1.2.4
  MOCK_DIGEST=$(printf '%064d' 0)
  MOCK_HASH='sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA='
  : >"$MOCK_ASSET_CALLS"
}

update() {
  PATH="$WORK/bin:$PATH" bash "$ROOT/scripts/update-sakana-code" "$PACKAGE"
}

reject() {
  if update >"$WORK/output" 2>&1; then
    printf 'FAIL: accepted %s\n' "$1" >&2
    exit 1
  fi
  cmp "$PACKAGE" "$WORK/before"
}

reset_case
result=$(update)
jq -e '.update == true and .version == "1.2.4"' <<<"$result" >/dev/null
sed -E \
  -e 's/^  version = "[^"]+";$/  version = "1.2.4";/' \
  -e "s|^    hash = \"[^\"]+\";$|    hash = \"$MOCK_HASH\";|" \
  "$WORK/before" >"$WORK/expected"
cmp "$PACKAGE" "$WORK/expected"
[ "$(wc -l <"$MOCK_ASSET_CALLS")" -eq 1 ]

for version in 1.2.3 1.2.2; do
  reset_case
  MOCK_VERSION=$version
  result=$(update)
  jq -e '.update == false and .version == "1.2.3"' <<<"$result" >/dev/null
  cmp "$PACKAGE" "$WORK/before"
  [ ! -s "$MOCK_ASSET_CALLS" ]
done

reset_case
MOCK_VERSION=1.2.4-prerelease reject 'prerelease'
MOCK_DIGEST=invalid reject 'invalid checksum'
[ ! -s "$MOCK_ASSET_CALLS" ]
MOCK_HASH='sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAE=' reject 'checksum mismatch'
