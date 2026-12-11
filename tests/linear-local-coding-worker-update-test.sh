#!/usr/bin/env bash
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
export MOCK_ENVELOPE="$WORK/channel.json"
export MOCK_MANIFEST="$WORK/manifest.json"
export MOCK_CALLS="$WORK/calls"
export MOCK_PACKAGE="$WORK/package.nix"
REAL_CHMOD=$(command -v chmod)
REAL_MV=$(command -v mv)
export REAL_CHMOD REAL_MV

RELEASE_KEY_ID='projects/linear-1/locations/us-east1/keyRings/code-signing-keyring/cryptoKeys/local-coding-worker-manifests/cryptoKeyVersions/1'

fail() {
  printf 'FAIL: %s\n' "$*" >&2
  exit 1
}

mkdir -p "$WORK/bin"
cat >"$WORK/bin/curl" <<'SH'
#!/usr/bin/env bash
set -euo pipefail
if [ "$*" = '-fsSL --retry 3 https://releases.linear.app/local-coding-worker/channels/prod.json' ]; then
  [ "${MOCK_CURL_FAIL:-0}" = 0 ]
  cat "$MOCK_ENVELOPE"
  exit 0
fi
exit 1
SH
cat >"$WORK/bin/openssl" <<'SH'
#!/usr/bin/env bash
set -euo pipefail
[ "$1 $2 $3" = 'dgst -sha256 -verify' ]
[ "$5" = '-signature' ]
[ -s "$4" ]
[ -s "$6" ]
[ -s "$7" ]
grep -q 'MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAE4fvAn5V7ZHGyB0r5c02/sjpKbw4I' "$4"
[ "${MOCK_SIG_FAIL:-0}" = 0 ]
SH
cat >"$WORK/bin/nix" <<'SH'
#!/usr/bin/env bash
set -euo pipefail
if [ "$1" = hash ]; then
  [ "$1 $2 $3 $4 $5 $6" = 'hash convert --hash-algo sha256 --to sri' ]
  [ "$#" -eq 7 ]
  [[ $7 =~ ^[0-9a-f]{64}$ ]]
  printf 'sha256-'
  hex=$7
  for ((i = 0; i < ${#hex}; i += 2)); do
    printf '%b' "\\x${hex:i:2}"
  done | base64
  exit 0
fi
[ "$1 $2 $3 $4 $5" = 'store prefetch-file --json --hash-type sha256' ]
printf '%s\n' "$6" >>"$MOCK_CALLS"
target=${6##*/linear-local-coding-worker-}
target=${target%.tar.gz}
[ "${MOCK_DOWNLOAD_FAIL:-}" != "$target" ]
hex=$(jq -er --arg target "$target" '.release.artifacts[] | select(.platform == $target) | .sha256' "$MOCK_MANIFEST")
if [ "${MOCK_MISMATCH:-}" = "$target" ]; then
  hex=$(printf '%064d' 9)
fi
hash=$("$0" hash convert --hash-algo sha256 --to sri "$hex")
jq -nc --arg hash "${MOCK_BAD_HASH:-$hash}" '{hash: $hash}'
SH
cat >"$WORK/bin/chmod" <<'SH'
#!/usr/bin/env bash
set -euo pipefail
[ "${MOCK_CHMOD_FAIL:-0}" = 0 ]
exec "$REAL_CHMOD" "$@"
SH
cat >"$WORK/bin/mv" <<'SH'
#!/usr/bin/env bash
set -euo pipefail
[ "${MOCK_MV_FAIL:-0}" = 0 ]
exec "$REAL_MV" "$@"
SH
chmod +x "$WORK/bin/"*

OLD_BUILD='641.1-aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa'
NEW_BUILD='642.1-bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb'

cat >"$WORK/base.nix" <<NIX
let
  version = "$OLD_BUILD";
  hashes = {
    x86_64-linux = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=";
    aarch64-linux = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=";
  };
in
{
  pname = "linear-local-coding-worker";
  inherit version hashes;
}
NIX

write_envelope() {
  local manifest_file=$1
  local key_id=${2:-$RELEASE_KEY_ID}
  local payload sig
  payload=$(base64 -w 0 "$manifest_file")
  sig=$(printf 'mock-signature' | base64 -w 0)
  jq -nc --arg payload "$payload" --arg signature "$sig" --arg keyId "$key_id" \
    '{payload: $payload, signature: $signature, keyId: $keyId}' >"$MOCK_ENVELOPE"
}

jq -n --arg buildId "$NEW_BUILD" '
  {
    schemaVersion: 1,
    channel: "prod",
    release: {
      schemaVersion: 1,
      buildId: $buildId,
      artifacts: [
        {
          platform: "linux-x64",
          path: "linear-local-coding-worker-linux-x64.tar.gz",
          sha256: ("1" * 64),
          size: 53000000,
          minimumOsVersion: "2.28"
        },
        {
          platform: "linux-arm64",
          path: "linear-local-coding-worker-linux-arm64.tar.gz",
          sha256: ("2" * 64),
          size: 52000000,
          minimumOsVersion: "2.28"
        }
      ]
    }
  }
' >"$WORK/valid-manifest.json"

reset_case() {
  cp "$WORK/valid-manifest.json" "$MOCK_MANIFEST"
  write_envelope "$MOCK_MANIFEST"
  cp "$WORK/base.nix" "$MOCK_PACKAGE"
  cp "$MOCK_PACKAGE" "$WORK/before.nix"
  : >"$MOCK_CALLS"
}

update() {
  PATH="$WORK/bin:$PATH" bash "$ROOT/scripts/update-linear-local-coding-worker" "$MOCK_PACKAGE"
}

reject() {
  if update >"$WORK/output" 2>&1; then
    fail "$1 was accepted"
  fi
  cmp "$WORK/before.nix" "$MOCK_PACKAGE" || fail "$1 changed the package"
  [ "$(find "$WORK" -name 'package.nix.*' | wc -l)" -eq 0 ] || fail "$1 left a temporary package"
}

systems=(x86_64-linux aarch64-linux)
targets=(linux-x64 linux-arm64)

reset_case
result=$(update)
jq -e --arg v "$NEW_BUILD" '.update == true and .version == $v' <<<"$result" >/dev/null
[ "$(wc -l <"$MOCK_CALLS")" -eq 2 ] || fail 'must download both Linux artifacts'
printf '%s\n' \
  "https://releases.linear.app/local-coding-worker/releases/$NEW_BUILD/linear-local-coding-worker-linux-x64.tar.gz" \
  "https://releases.linear.app/local-coding-worker/releases/$NEW_BUILD/linear-local-coding-worker-linux-arm64.tar.gz" \
  >"$WORK/expected-urls"
cmp "$WORK/expected-urls" "$MOCK_CALLS" || fail 'unexpected artifact URLs or ordering'
cp "$MOCK_PACKAGE" "$WORK/updated.nix"
sed "s/$OLD_BUILD/$NEW_BUILD/" "$WORK/base.nix" >"$WORK/expected.nix"
for i in "${!systems[@]}"; do
  hex=$(jq -r --arg target "${targets[$i]}" '.release.artifacts[] | select(.platform == $target) | .sha256' "$MOCK_MANIFEST")
  hash=$("$WORK/bin/nix" hash convert --hash-algo sha256 --to sri "$hex")
  sed -i -E "s|^    ${systems[$i]} = .*|    ${systems[$i]} = \"$hash\";|" "$WORK/expected.nix"
done
cmp "$WORK/expected.nix" "$MOCK_PACKAGE" || fail 'unexpected package changes or system mapping'
[ "$(stat -c '%a' "$MOCK_PACKAGE")" = 644 ]
: >"$MOCK_CALLS"
result=$(update)
jq -e --arg v "$NEW_BUILD" '.update == false and .version == $v' <<<"$result" >/dev/null
[ ! -s "$MOCK_CALLS" ] || fail 'repeat update downloaded artifacts'
cmp "$WORK/updated.nix" "$MOCK_PACKAGE"

for build_id in \
  "$OLD_BUILD" \
  '640.9-cccccccccccccccccccccccccccccccccccccccc' \
  '99.1-cccccccccccccccccccccccccccccccccccccccc'; do
  reset_case
  jq --arg v "$build_id" '.release.buildId = $v' "$MOCK_MANIFEST" >"$WORK/changed"
  mv "$WORK/changed" "$MOCK_MANIFEST"
  write_envelope "$MOCK_MANIFEST"
  result=$(update)
  jq -e --arg v "$OLD_BUILD" '.update == false and .version == $v' <<<"$result" >/dev/null
  cmp "$WORK/before.nix" "$MOCK_PACKAGE"
  [ ! -s "$MOCK_CALLS" ] || fail 'no-change or downgrade downloaded artifacts'
done

reset_case
MOCK_SIG_FAIL=1 reject 'invalid signature'
[ ! -s "$MOCK_CALLS" ] || fail 'invalid signature initiated download'

reset_case
write_envelope "$MOCK_MANIFEST" 'projects/other/key'
reject 'unexpected keyId'
[ ! -s "$MOCK_CALLS" ] || fail 'unexpected keyId initiated download'

for expression in \
  '.schemaVersion = 2' \
  '.channel = "beta"' \
  '.release.schemaVersion = 2' \
  '.release.buildId = "642.1-short"' \
  '.release.buildId = "0.1-bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"' \
  '.release.buildId = "642.1-BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB"' \
  '.release.buildId = null' \
  '.release.artifacts = []'; do
  reset_case
  jq "$expression" "$MOCK_MANIFEST" >"$WORK/changed"
  mv "$WORK/changed" "$MOCK_MANIFEST"
  write_envelope "$MOCK_MANIFEST"
  reject "manifest $expression"
  [ ! -s "$MOCK_CALLS" ] || fail 'invalid manifest initiated download'
done

for target in "${targets[@]}"; do
  for expression in \
    '.path = "wrong.tar.gz"' \
    '.sha256 = "bad"' \
    '.sha256 = ("A" * 64)' \
    '.sha256 = null'; do
    reset_case
    jq --arg target "$target" "(.release.artifacts[] | select(.platform == \$target)) |= ($expression)" "$MOCK_MANIFEST" >"$WORK/changed"
    mv "$WORK/changed" "$MOCK_MANIFEST"
    write_envelope "$MOCK_MANIFEST"
    reject "$target: $expression"
    [ ! -s "$MOCK_CALLS" ] || fail 'invalid artifact initiated download'
  done
  reset_case
  MOCK_MISMATCH="$target" reject "$target checksum mismatch"
  reset_case
  MOCK_DOWNLOAD_FAIL="$target" reject "$target download failure"
done

reset_case
MOCK_BAD_HASH='sha256-bad' reject 'invalid downloaded hash'
reset_case
MOCK_CURL_FAIL=1 reject 'channel request failure'
reset_case
printf 'not json' >"$MOCK_ENVELOPE"
reject 'invalid envelope JSON'
reset_case
MOCK_CHMOD_FAIL=1 reject 'atomic chmod failure'
reset_case
MOCK_MV_FAIL=1 reject 'atomic rename failure'

for operation in missing-version duplicate-version invalid-version; do
  reset_case
  case "$operation" in
    missing-version) sed -i '/^  version = /d' "$MOCK_PACKAGE" ;;
    duplicate-version) printf '  version = "%s";\n' "$OLD_BUILD" >>"$MOCK_PACKAGE" ;;
    invalid-version) sed -i "s/$OLD_BUILD/invalid/" "$MOCK_PACKAGE" ;;
  esac
  cp "$MOCK_PACKAGE" "$WORK/before.nix"
  reject "$operation"
done
for system in "${systems[@]}"; do
  for operation in missing duplicate invalid; do
    reset_case
    case "$operation" in
      missing) sed -i "/^    $system = /d" "$MOCK_PACKAGE" ;;
      duplicate) printf '    %s = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=";\n' "$system" >>"$MOCK_PACKAGE" ;;
      invalid) sed -i "s|^    $system = .*|    $system = \"sha256-bad\";|" "$MOCK_PACKAGE" ;;
    esac
    cp "$MOCK_PACKAGE" "$WORK/before.nix"
    reject "$operation $system hash"
  done
done
