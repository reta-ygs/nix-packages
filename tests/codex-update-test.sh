#!/usr/bin/env bash
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
export MOCK_RELEASE="$WORK/release.json" MOCK_CALLS="$WORK/calls"
export MOCK_PACKAGE="$WORK/package.nix"
REAL_CHMOD=$(command -v chmod)
REAL_MV=$(command -v mv)
export REAL_CHMOD REAL_MV

fail() {
  printf 'FAIL: %s\n' "$*" >&2
  exit 1
}

mkdir -p "$WORK/bin"
cat >"$WORK/bin/gh" <<'SH'
#!/usr/bin/env bash
set -euo pipefail
[ "$*" = 'api repos/openai/codex/releases/latest' ]
[ "${MOCK_API_FAIL:-0}" = 0 ]
cat "$MOCK_RELEASE"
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
asset=${6##*/}
target=${asset#codex-package-}
target=${target%.tar.gz}
[ "${MOCK_DOWNLOAD_FAIL:-}" != "$target" ]
digest=$(jq -er --arg name "$asset" '.assets[] | select(.name == $name) | .digest' "$MOCK_RELEASE")
hex=${digest#sha256:}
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

cat >"$WORK/base.nix" <<'NIX'
let
  version = "0.177.2";
  hashes = {
    x86_64-linux = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=";
    aarch64-linux = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=";
  };
in
{
  pname = "codex";
  inherit version hashes;
}
NIX

jq -n '
  {
    tag_name: "rust-v0.177.3",
    draft: false,
    prerelease: false,
    assets: (
      ["x86_64-unknown-linux-musl", "aarch64-unknown-linux-musl"]
      | to_entries
      | map({
          name: ("codex-package-" + .value + ".tar.gz"),
          browser_download_url: ("https://github.com/openai/codex/releases/download/rust-v0.177.3/codex-package-" + .value + ".tar.gz"),
          digest: ("sha256:" + ((.key + 1 | tostring) * 64))
        })
    )
  }
' >"$WORK/valid.json"

reset_case() {
  cp "$WORK/valid.json" "$MOCK_RELEASE"
  cp "$WORK/base.nix" "$MOCK_PACKAGE"
  cp "$MOCK_PACKAGE" "$WORK/before.nix"
  : >"$MOCK_CALLS"
}

update() {
  PATH="$WORK/bin:$PATH" bash "$ROOT/scripts/update-codex" "$MOCK_PACKAGE"
}

reject() {
  if update >"$WORK/output" 2>&1; then
    fail "$1 was accepted"
  fi
  cmp "$WORK/before.nix" "$MOCK_PACKAGE" || fail "$1 changed the package"
  [ "$(find "$WORK" -name 'package.nix.*' | wc -l)" -eq 0 ] || fail "$1 left a temporary package"
}

reset_case
result=$(update)
jq -e '.update == true and .version == "0.177.3"' <<<"$result" >/dev/null
[ "$(wc -l <"$MOCK_CALLS")" -eq 2 ] || fail 'must download both Linux artifacts'
jq -r '.assets[].browser_download_url' "$MOCK_RELEASE" >"$WORK/expected-urls"
cmp "$WORK/expected-urls" "$MOCK_CALLS" || fail 'unexpected artifact URLs or ordering'
cp "$MOCK_PACKAGE" "$WORK/updated.nix"
sed 's/0.177.2/0.177.3/' "$WORK/base.nix" >"$WORK/expected.nix"
systems=(x86_64-linux aarch64-linux)
targets=(x86_64-unknown-linux-musl aarch64-unknown-linux-musl)
for i in "${!systems[@]}"; do
  asset="codex-package-${targets[$i]}.tar.gz"
  digest=$(jq -r --arg name "$asset" '.assets[] | select(.name == $name) | .digest' "$MOCK_RELEASE")
  hash=$("$WORK/bin/nix" hash convert --hash-algo sha256 --to sri "${digest#sha256:}")
  sed -i -E "s|^    ${systems[$i]} = .*|    ${systems[$i]} = \"$hash\";|" "$WORK/expected.nix"
done
cmp "$WORK/expected.nix" "$MOCK_PACKAGE" || fail 'unexpected package changes or system mapping'
[ "$(stat -c '%a' "$MOCK_PACKAGE")" = 644 ]
: >"$MOCK_CALLS"
result=$(update)
jq -e '.update == false and .version == "0.177.3"' <<<"$result" >/dev/null
[ ! -s "$MOCK_CALLS" ] || fail 'repeat update downloaded artifacts'
cmp "$WORK/updated.nix" "$MOCK_PACKAGE"

for tag in rust-v0.177.2 rust-v0.177.1 rust-v0.99.0; do
  reset_case
  jq --arg tag "$tag" '.tag_name = $tag | .assets |= map(.browser_download_url |= sub("/rust-v0.177.3/"; "/" + $tag + "/"))' \
    "$MOCK_RELEASE" >"$WORK/changed"
  mv "$WORK/changed" "$MOCK_RELEASE"
  result=$(update)
  jq -e '.update == false and .version == "0.177.2"' <<<"$result" >/dev/null
  cmp "$WORK/before.nix" "$MOCK_PACKAGE"
  [ ! -s "$MOCK_CALLS" ] || fail 'no-change or downgrade downloaded artifacts'
done

for expression in \
  '.tag_name = "rust-v0.177.3;echo unsafe"' \
  '.tag_name = "rust-v0.177.3-alpha.1"' \
  '.tag_name = "v0.177.3"' \
  '.tag_name = "0.177.3"' \
  '.tag_name = "rust-v00.177.3"' \
  '.tag_name = "rust-v0.0177.3"' \
  '.tag_name = "rust-v0.177.03"' \
  '.tag_name = "rust-v0.177.3\n"' \
  '.tag_name = null' \
  '.draft = true' \
  '.prerelease = true' \
  'del(.draft)' \
  '.assets = []' \
  '.assets += [.assets[0]]'; do
  reset_case
  jq "$expression" "$MOCK_RELEASE" >"$WORK/changed"
  mv "$WORK/changed" "$MOCK_RELEASE"
  reject "$expression"
  [ ! -s "$MOCK_CALLS" ] || fail 'invalid metadata initiated download'
done

for idx in 0 1; do
  target=${targets[$idx]}
  for expression in \
    ".assets[$idx].browser_download_url = \"https://example.com/asset\"" \
    ".assets[$idx].browser_download_url |= sub(\"/rust-v0.177.3/\"; \"/rust-v0.177.4/\")" \
    ".assets[$idx].digest = \"sha256:bad\"" \
    ".assets[$idx].digest = (\"sha256:\" + (\"A\" * 64))" \
    ".assets[$idx].digest = null" \
    "del(.assets[$idx].digest)"; do
    reset_case
    jq "$expression" "$MOCK_RELEASE" >"$WORK/changed"
    mv "$WORK/changed" "$MOCK_RELEASE"
    reject "$target: $expression"
    [ ! -s "$MOCK_CALLS" ] || fail 'must validate all release assets before downloading'
  done
  reset_case
  MOCK_MISMATCH="$target" reject "$target checksum mismatch"
  reset_case
  MOCK_DOWNLOAD_FAIL="$target" reject "$target download failure"
done

reset_case
MOCK_BAD_HASH='sha256-bad' reject 'invalid downloaded hash'
reset_case
MOCK_API_FAIL=1 reject 'GitHub API failure'
reset_case
printf 'not json' >"$MOCK_RELEASE"
reject 'invalid API response'
reset_case
MOCK_CHMOD_FAIL=1 reject 'atomic chmod failure'
[ "$(wc -l <"$MOCK_CALLS")" -eq 2 ]
reset_case
MOCK_MV_FAIL=1 reject 'atomic rename failure'
[ "$(wc -l <"$MOCK_CALLS")" -eq 2 ]

for operation in missing-version duplicate-version invalid-version; do
  reset_case
  case "$operation" in
    missing-version) sed -i '/^  version = /d' "$MOCK_PACKAGE" ;;
    duplicate-version) printf '  version = "0.177.2";\n' >>"$MOCK_PACKAGE" ;;
    invalid-version) sed -i 's/0.177.2/0.177.2-alpha/' "$MOCK_PACKAGE" ;;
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
