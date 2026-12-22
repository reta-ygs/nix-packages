#!/usr/bin/env bash
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
pin="$work/pin.json"
export feed="$work/feed.json"

curl() {
  [ "$*" = "-fsSL --retry 3 https://dl.earendil.com/pi-roam/stable/manifest.json" ] || return 1
  cat "$feed"
}
export -f curl

update() {
  bash "$root/scripts/update-pi-roam" "$pin"
}

cp "$root/nix/pkgs/pi-roam-manifest.json" "$feed"
jq '.build = "200001010000"' "$feed" >"$pin"
update | jq -e --arg version "$(jq -r .build "$feed")" '.update and .version == $version' >/dev/null
cmp "$feed" "$pin"
update | jq -e '.update == false' >/dev/null
cp "$pin" "$work/before"
jq '.build = "200001010000" | .pieces["pi-roam"].file = "pi-roam-200001010000.tar.gz"' "$pin" >"$feed"
update | jq -e '.update == false' >/dev/null
cmp "$work/before" "$pin"

for filter in 'del(.node)' '.node = null' '.node = "latest"' '.format = 3' '.pieces.piEnv["linux-arm64"].sha256 = "invalid"' \
  '.pieces.node["linux-x64"].file = "../invalid.tar.gz"' 'del(.pieces["pi-roam"])'; do
  jq "$filter" "$work/before" >"$feed"
  if update; then exit 1; fi
  cmp "$work/before" "$pin"
done
