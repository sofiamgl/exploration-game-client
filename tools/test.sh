#!/usr/bin/env bash
# Runs the client's tests headless with the pinned Godot (fetched on first
# use). Fails on a failed test, on any script error Godot reports, which a
# GDScript test cannot catch itself, and on any warning the editor would show.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
godot="$("$root/tools/get_godot.sh")"
log="$(mktemp)"
trap 'rm -rf "$log"' EXIT

# Importing first builds the class cache that class_name lookups need.
"$godot" --headless --path "$root" --import > "$log" 2>&1 || { cat "$log"; exit 1; }

# -d prints the warnings the editor's debugger shows; stdin closed so a
# script error cannot stop at the debugger's prompt.
"$godot" --headless -d --path "$root" -s res://tests/load_all_scripts.gd < /dev/null > "$log" 2>&1 || true
if grep -qE '^(WARNING|SCRIPT ERROR|ERROR):' "$log"; then
  grep -A1 -E '^(WARNING|SCRIPT ERROR|ERROR):' "$log"
  echo "FAILED: Godot reported warnings or errors in the scripts (see above)." >&2
  exit 1
fi

status=0
"$godot" --headless --path "$root" -s res://tests/run_tests.gd 2>&1 | tee "$log" || status=$?

if grep -qE 'SCRIPT ERROR|Parse Error|^ERROR:' "$log"; then
  echo "FAILED: Godot reported errors (see above)." >&2
  exit 1
fi
exit "$status"
