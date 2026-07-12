#!/usr/bin/env bash
# brain-sync shared helpers — global carrier repo config + project keying.
# Sourced by export.sh, import.sh, setup-carrier.sh. Not meant to be run directly.

BRAIN_SYNC_HOME="${BRAIN_SYNC_HOME:-$HOME/.claude/brain-sync}"
CONFIG_FILE="$BRAIN_SYNC_HOME/config"
CARRIER_CLONE="$BRAIN_SYNC_HOME/carrier"

# Prints the configured carrier repo URL, or returns 1 if none is set.
read_carrier_repo() {
  [ -f "$CONFIG_FILE" ] || return 1
  local url
  url="$(sed -n 's/^CARRIER_REPO=//p' "$CONFIG_FILE" | tail -1)"
  [ -n "$url" ] || return 1
  echo "$url"
}

# Deterministic, filesystem-safe key for a project: prefers its git remote
# (stable across machines/clone locations), falls back to the folder name.
project_key() {
  local repo_root="$1"
  local remote
  remote="$(git -C "$repo_root" remote get-url origin 2>/dev/null || true)"
  local raw
  if [ -n "$remote" ]; then
    raw="$(echo "$remote" | sed -E 's#^[a-zA-Z]+://[^/]*/##; s#^[^@]*@[^:]*:##; s#\.git$##')"
  else
    raw="$(basename "$repo_root")"
  fi
  echo "$raw" | tr -c 'A-Za-z0-9._-' '-' | sed -E 's/-+/-/g; s/^-|-$//g'
}

# Clones the carrier repo locally on first use, or fast-forward pulls it on
# every later call. Bootstraps the remote itself if it's a brand-new empty repo.
ensure_carrier_clone() {
  local carrier_repo="$1"
  mkdir -p "$BRAIN_SYNC_HOME"
  if [ -d "$CARRIER_CLONE/.git" ]; then
    git -C "$CARRIER_CLONE" remote set-url origin "$carrier_repo"
    local branch
    branch="$(git -C "$CARRIER_CLONE" symbolic-ref --short HEAD 2>/dev/null || echo main)"
    git -C "$CARRIER_CLONE" fetch --quiet origin "$branch" 2>/dev/null || true
    git -C "$CARRIER_CLONE" pull --quiet --ff-only origin "$branch" 2>/dev/null || true
    return 0
  fi
  rm -rf "$CARRIER_CLONE"
  if git clone --quiet "$carrier_repo" "$CARRIER_CLONE" 2>/dev/null; then
    return 0
  fi
  # Clone failed — likely a brand-new empty remote repo. Bootstrap it.
  mkdir -p "$CARRIER_CLONE"
  git -C "$CARRIER_CLONE" init --quiet -b main
  git -C "$CARRIER_CLONE" remote add origin "$carrier_repo"
  echo "# Claude brain-sync carrier" > "$CARRIER_CLONE/README.md"
  echo "Private storage for Claude Code auto-memory bundles. Keep this repo private." >> "$CARRIER_CLONE/README.md"
  git -C "$CARRIER_CLONE" add README.md
  git -C "$CARRIER_CLONE" -c user.email="brain-sync@local" -c user.name="brain-sync" \
    commit --quiet -m "init carrier"
  git -C "$CARRIER_CLONE" push --quiet -u origin main
}

# Physically resolves base/rel to an absolute path with no ".." segments,
# using cd+pwd (bash builtins) rather than string concatenation. This matters
# on Windows git-bash/MSYS: mkdir -p and tar -C do NOT collapse a literal ".."
# path segment the way POSIX tools do — they create/address a folder actually
# named ".." instead of stepping up to the parent. Walks up from rel to the
# deepest already-existing ancestor, resolves that physically, then
# re-appends any not-yet-created trailing components as plain names (which by
# construction cannot themselves contain "..").
resolve_path() {
  local base="$1" rel="$2"
  local abs="$base/$rel"
  local existing="$abs" tail=""
  while [ ! -d "$existing" ] && [ "$existing" != "/" ]; do
    tail="$(basename "$existing")${tail:+/$tail}"
    existing="$(dirname "$existing")"
  done
  local resolved
  resolved="$(cd "$existing" && pwd -P)"
  if [ -n "$tail" ]; then
    echo "$resolved/$tail"
  else
    echo "$resolved"
  fi
}
