#!/usr/bin/env bash
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir "$work/bin"
export LATEST="$work/latest" MANIFEST="$work/manifest.json" CALLS="$work/downloads"
export REAL_NIX
REAL_NIX=$(command -v nix)

sha_x64=$(printf '%064x' 1)
sha_arm64=$(printf '%064x' 2)
sha_darwin=$(printf '%064x' 3)
export HASH_X64 HASH_ARM64 HASH_DARWIN
HASH_X64=$(nix hash convert --hash-algo sha256 --to sri "$sha_x64")
HASH_ARM64=$(nix hash convert --hash-algo sha256 --to sri "$sha_arm64")
HASH_DARWIN=$(nix hash convert --hash-algo sha256 --to sri "$sha_darwin")

cat >"$work/bin/curl" <<'SH'
#!/usr/bin/env bash
set -euo pipefail
base='https://downloads.claude.ai/claude-code-releases'
if [ "$*" = "-fsSL --retry 3 $base/latest" ]; then
  cat "$LATEST"
  exit 0
fi
version=$(cat "$LATEST")
[ "$*" = "-fsSL --retry 3 $base/$version/manifest.zst.json" ]
cat "$MANIFEST"
SH
cat >"$work/bin/nix" <<'SH'
#!/usr/bin/env bash
set -euo pipefail
if [ "$1" = hash ]; then
  exec "$REAL_NIX" "$@"
fi
[ "$1 $2 $3 $4 $5" = 'store prefetch-file --json --hash-type sha256' ]
version=$(cat "$LATEST")
base="https://downloads.claude.ai/claude-code-releases/$version"
case "$6" in
  "$base/linux-x64/claude.zst") hash=${ACTUAL_X64:-$HASH_X64} ;;
  "$base/linux-arm64/claude.zst") hash=${ACTUAL_ARM64:-$HASH_ARM64} ;;
  "$base/darwin-arm64/claude.zst") hash=${ACTUAL_DARWIN:-$HASH_DARWIN} ;;
  *) exit 1 ;;
esac
printf '%s\n' "$6" >>"$CALLS"
jq -nc --arg hash "$hash" '{hash: $hash}'
SH
chmod +x "$work/bin/"*
export PATH="$work/bin:$PATH"

recipe="$work/claude-code.nix"
sed -E 's/^  version = .*;/  version = "2.1.300";/' \
  "$root/nix/pkgs/claude-code.nix" >"$work/before"

update() {
  bash "$root/scripts/update-claude-code" "$recipe"
}

write_release() {
  printf '%s' "$1" >"$LATEST"
  jq -nc \
    --arg version "$1" \
    --arg x64 "$sha_x64" \
    --arg arm64 "$sha_arm64" \
    --arg darwin "$sha_darwin" '{
      version: $version,
      platforms: {
        "linux-x64": { binary: "claude.zst", checksum: $x64 },
        "linux-arm64": { binary: "claude.zst", checksum: $arm64 },
        "darwin-arm64": { binary: "claude.zst", checksum: $darwin }
      }
    }' >"$MANIFEST"
}

cp "$work/before" "$recipe"
write_release 2.1.301
update | jq -e '.update and .version == "2.1.301"' >/dev/null
grep -Fx '  version = "2.1.301";' "$recipe"
grep -Fx "    linux-x64 = \"$sha_x64\";" "$recipe"
grep -Fx "    linux-arm64 = \"$sha_arm64\";" "$recipe"
grep -Fx "    darwin-arm64 = \"$sha_darwin\";" "$recipe"
[ "$(wc -l <"$CALLS")" -eq 3 ]

# Same version does not update or prefetch
update | jq -e '(.update | not) and .version == "2.1.301"' >/dev/null
[ "$(wc -l <"$CALLS")" -eq 3 ]

# Older version does not downgrade
write_release 2.1.299
update | jq -e '(.update | not) and .version == "2.1.301"' >/dev/null
[ "$(wc -l <"$CALLS")" -eq 3 ]

# Reject invalid manifest mutations without prefetching or modifying recipe
for mutation in \
  '.version = "2.1.999"' \
  '.platforms["linux-x64"].binary = "other.zst"' \
  '.platforms["linux-arm64"].checksum = "not-hex"' \
  'del(.platforms["darwin-arm64"])'; do
  cp "$work/before" "$recipe"
  write_release 2.1.301
  jq "$mutation" "$MANIFEST" >"$work/rejected"
  mv "$work/rejected" "$MANIFEST"
  : >"$CALLS"
  if update; then exit 1; fi
  [ ! -s "$CALLS" ]
  cmp "$work/before" "$recipe"
done

# Reject checksum mismatch during prefetch
cp "$work/before" "$recipe"
write_release 2.1.301
if ACTUAL_X64=wrong update; then exit 1; fi
cmp "$work/before" "$recipe"
