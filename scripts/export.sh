#!/usr/bin/env bash
# brain-sync export — bundle this machine's Claude brain for the current
# project and push it to the global private carrier repo.
# Usage: export.sh <memory-dir>
#   <memory-dir>  the running Claude's auto-memory directory (from its system prompt)
# Per-project extras config: <repo>/.claude/brain-sync.conf (optional).
# Requires a carrier repo — run setup-carrier.sh once first if none is configured.
# Cross-platform: bash + tar + git only (macOS, Linux, Windows Git Bash).
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=common.sh
. "$HERE/common.sh"

MEMORY_DIR="${1:?usage: export.sh <memory-dir>}"
REPO_ROOT="$(git rev-parse --show-toplevel)"
EXTRAS_CONF="$REPO_ROOT/.claude/brain-sync.conf"

[ -d "$MEMORY_DIR" ] || { echo "error: memory dir not found: $MEMORY_DIR" >&2; exit 1; }
[ -f "$MEMORY_DIR/MEMORY.md" ] || echo "warning: no MEMORY.md in $MEMORY_DIR (empty brain?)" >&2

CARRIER_REPO="$(read_carrier_repo || true)"
if [ -z "${CARRIER_REPO:-}" ]; then
  echo "error: no carrier repo configured yet." >&2
  echo "  one-time setup: bash \"$HERE/setup-carrier.sh\" <your-private-repo-url>" >&2
  echo "  every future project's export/import will reuse it automatically." >&2
  exit 2
fi

ensure_carrier_clone "$CARRIER_REPO"
KEY="$(project_key "$REPO_ROOT")"
BRAIN="$CARRIER_CLONE/$KEY"

rm -rf "$BRAIN"
mkdir -p "$BRAIN/extras"

# 1. Memory: verbatim copy of the auto-memory directory.
cp -R "$MEMORY_DIR/." "$BRAIN/memory/"
MEM_COUNT=$(find "$BRAIN/memory" -type f | wc -l | tr -d ' ')

# 2. Extras: tar each configured folder (small, excludes applied).
# COPYFILE_DISABLE stops macOS's bsdtar from generating AppleDouble (._*)
# resource-fork sidecar files in the first place; the --exclude below also
# catches any that already exist on disk from some other source.
export COPYFILE_DISABLE=1
EXTRA_NAMES=""
if [ -f "$EXTRAS_CONF" ]; then
  while IFS='|' read -r name src dest excludes; do
    case "$name" in ''|\#*) continue ;; esac
    SRC_ABS="$(resolve_path "$REPO_ROOT" "$src")"
    [ -d "$SRC_ABS" ] || { echo "warning: extra '$name' source missing: $SRC_ABS — skipped" >&2; continue; }
    EXCL_ARGS=(--exclude='._*' --exclude='.DS_Store')
    IFS=':' read -ra EX <<< "$excludes"
    for e in "${EX[@]}"; do [ -n "$e" ] && EXCL_ARGS+=("--exclude=$e"); done
    tar -C "$SRC_ABS" -czf "$BRAIN/extras/$name.tgz" "${EXCL_ARGS[@]}" .
    printf '%s|%s\n' "$name" "$dest" >> "$BRAIN/extras/destinations.conf"
    EXTRA_NAMES="$EXTRA_NAMES $name"
  done < "$EXTRAS_CONF"
fi

# 3. Manifest + a human-readable snapshot of where the repo stood.
GIT_HEAD=$(git -C "$REPO_ROOT" rev-parse --short HEAD 2>/dev/null || echo "none")
cat > "$BRAIN/manifest.json" <<EOF
{
  "exported_at_utc": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "source_host": "$(hostname)",
  "source_project_path": "$REPO_ROOT",
  "project_key": "$KEY",
  "git_head": "$GIT_HEAD",
  "memory_files": $MEM_COUNT,
  "extras": "$(echo $EXTRA_NAMES | xargs)"
}
EOF
{
  echo "# Repo state at export ($(date -u +%Y-%m-%dT%H:%M:%SZ))"
  echo; echo "## Last commits"; git -C "$REPO_ROOT" log --oneline -10 2>/dev/null || true
  echo; echo "## Uncommitted at export time"; git -C "$REPO_ROOT" status --short 2>/dev/null || true
} > "$BRAIN/snapshot.txt"

# 4. Commit + push to the carrier repo (project-scoped subfolder).
cd "$CARRIER_CLONE"
git add "$KEY"
if git diff --cached --quiet; then
  echo "brain exported → carrier repo, project '$KEY' (no changes since last export)"
else
  git -c user.email="brain-sync@local" -c user.name="brain-sync" \
    commit --quiet -m "export: $KEY @ $GIT_HEAD ($(date -u +%Y-%m-%dT%H:%M:%SZ))"
  git push --quiet origin HEAD
  echo "brain exported → carrier repo, project '$KEY'"
fi
echo "  memory files : $MEM_COUNT"
echo "  extras       :$(echo "$EXTRA_NAMES" | sed 's/^$/ (none)/')"
echo "  bundle size  : $(du -sh "$BRAIN" | cut -f1)"
