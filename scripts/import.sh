#!/usr/bin/env bash
# brain-sync import — pull this project's bundle from the global private
# carrier repo and restore it on this machine.
# Usage: import.sh <memory-dir> [--force]
#   <memory-dir>  the running Claude's auto-memory directory (from its system prompt)
#   --force       overwrite existing extras content at the destination
# Env: BRAIN_DEST_ROOT overrides the repo root used to resolve extra
#      destinations (mainly for testing).
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=common.sh
. "$HERE/common.sh"

MEMORY_DIR="${1:?usage: import.sh <memory-dir> [--force]}"
FORCE="${2:-}"
REPO_ROOT="$(git rev-parse --show-toplevel)"
DEST_ROOT="${BRAIN_DEST_ROOT:-$REPO_ROOT}"

CARRIER_REPO="$(read_carrier_repo || true)"
if [ -z "${CARRIER_REPO:-}" ]; then
  echo "error: no carrier repo configured yet." >&2
  echo "  one-time setup: bash \"$HERE/setup-carrier.sh\" <your-private-repo-url>" >&2
  exit 2
fi

ensure_carrier_clone "$CARRIER_REPO"
KEY="$(project_key "$REPO_ROOT")"
BRAIN="$CARRIER_CLONE/$KEY"

[ -d "$BRAIN/memory" ] || { echo "error: no bundle for project '$KEY' in the carrier repo (run export on the source machine first)" >&2; exit 1; }

echo "importing brain: $(cat "$BRAIN/manifest.json" 2>/dev/null || echo '(no manifest)')"

# 1. Memory: back up whatever exists, then restore the bundle verbatim.
mkdir -p "$MEMORY_DIR"
if [ -n "$(ls -A "$MEMORY_DIR" 2>/dev/null)" ]; then
  BACKUP="$(dirname "$MEMORY_DIR")/memory-backup-$(date +%Y%m%d-%H%M%S)"
  cp -R "$MEMORY_DIR" "$BACKUP"
  echo "  existing memory backed up → $BACKUP"
fi
rm -rf "${MEMORY_DIR:?}"/*
cp -R "$BRAIN/memory/." "$MEMORY_DIR/"
echo "  memory restored → $MEMORY_DIR ($(find "$MEMORY_DIR" -type f | wc -l | tr -d ' ') files)"

# 2. Extras: extract each tarball to its recorded destination. Skip if the
#    destination already has the content (detected via the tar's first entry)
#    unless --force.
if [ -f "$BRAIN/extras/destinations.conf" ]; then
  while IFS='|' read -r name dest; do
    [ -n "$name" ] || continue
    TGZ="$BRAIN/extras/$name.tgz"
    [ -f "$TGZ" ] || { echo "  warning: $name.tgz missing — skipped" >&2; continue; }
    DEST_ABS="$(resolve_path "$DEST_ROOT" "$dest")"
    mkdir -p "$DEST_ABS"
    MARKER=$(tar -tzf "$TGZ" | sed -n '2p' | sed 's|^\./||; s|/.*||')
    if [ -n "$MARKER" ] && [ -e "$DEST_ABS/$MARKER" ] && [ "$FORCE" != "--force" ]; then
      echo "  extra '$name': content already at $DEST_ABS — skipped (re-run with --force to overwrite)"
    else
      tar -C "$DEST_ABS" -xzf "$TGZ"
      echo "  extra '$name' restored → $DEST_ABS"
    fi
  done < "$BRAIN/extras/destinations.conf"
fi

echo "done. Claude: read MEMORY.md + indexed memories, then brief the user on where the project stands."
