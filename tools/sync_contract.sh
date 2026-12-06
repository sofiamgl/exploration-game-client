#!/usr/bin/env bash
# Copies the backend's contract/ folder, at the commit named in
# contract.lock, into contract/ (replacing it).
#
#   tools/sync_contract.sh                 copy at the locked commit
#   tools/sync_contract.sh --update [ref]  lock to the backend's ref (default HEAD), then copy
#
# The backend repo is ../exploration-game-backend, or $BACKEND_REPO.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
backend="${BACKEND_REPO:-$root/../exploration-game-backend}"
lock="$root/contract.lock"

if [[ ! -d "$backend/.git" ]]; then
  echo "No backend repo at $backend (set BACKEND_REPO)." >&2
  exit 1
fi

if [[ "${1:-}" == "--update" ]]; then
  commit="$(git -C "$backend" rev-parse --verify "${2:-HEAD}^{commit}")"
  printf '# The backend commit contract/ was copied from (tools/sync_contract.sh).\nbackend_commit=%s\n' "$commit" > "$lock"
fi

commit="$(sed -n 's/^backend_commit=//p' "$lock")"
if ! git -C "$backend" cat-file -e "$commit^{commit}" 2>/dev/null; then
  echo "The backend repo does not have commit $commit (fetch it, or push the branch that has it)." >&2
  exit 1
fi

rm -rf "$root/contract"
git -C "$backend" archive "$commit" contract | tar -x -C "$root"
echo "contract/ now matches backend commit ${commit:0:12}."
