#!/usr/bin/env bash
# Downloads the Godot version in tools/godot-version (the official Linux
# build, which also runs headless) into tools/.bin/, checked against the
# release's SHA-512 sums, and prints the binary's path. Does nothing but
# print the path when it is already there.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
version="$(tr -d '[:space:]' < "$root/tools/godot-version")"
zip="Godot_v${version}_linux.x86_64.zip"
dir="$root/tools/.bin/godot-$version"
binary="$dir/Godot_v${version}_linux.x86_64"

if [[ -x "$binary" ]]; then
  echo "$binary"
  exit 0
fi

base="https://github.com/godotengine/godot/releases/download/$version"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

echo "Downloading Godot $version..." >&2
curl -fsSL -o "$tmp/$zip" "$base/$zip"
curl -fsSL -o "$tmp/SHA512-SUMS.txt" "$base/SHA512-SUMS.txt"
(cd "$tmp" && grep "  $zip\$" SHA512-SUMS.txt | sha512sum --check --quiet) >&2

rm -rf "$dir" && mkdir -p "$dir"
if command -v unzip > /dev/null; then
  unzip -q "$tmp/$zip" -d "$dir"
else
  python3 -m zipfile -e "$tmp/$zip" "$dir"
fi
chmod +x "$binary"
echo "$binary"
