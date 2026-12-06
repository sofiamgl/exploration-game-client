#!/usr/bin/env bash
# Runs the client's tests headless with the pinned Godot (fetched on first
# use). Fails on a failed test, and on any script error Godot reports, which
# a GDScript test cannot catch itself.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
godot="$("$root/tools/get_godot.sh")"
log="$(mktemp)"
trap 'rm -rf "$log"' EXIT

# Importing first builds the class cache that class_name lookups need.
"$godot" --headless --path "$root" --import > "$log" 2>&1 || { cat "$log"; exit 1; }

status=0
"$godot" --headless --path "$root" -s res://tests/run_tests.gd 2>&1 | tee "$log" || status=$?

if grep -qE 'SCRIPT ERROR|Parse Error|^ERROR:' "$log"; then
  echo "FAILED: Godot reported errors (see above)." >&2
  exit 1
fi
exit "$status"
