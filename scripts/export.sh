#!/usr/bin/env bash
# brain-sync export — bundle this machine's Claude brain into .claude/brain/.
# Usage: export.sh <memory-dir>
#   <memory-dir>  the running Claude's auto-memory directory (from its system prompt)
# Per-project extras config: <repo>/.claude/brain-sync.conf (optional).
# Cross-platform: bash + tar + git only (macOS, Linux, Windows Git Bash).
set -euo pipefail

MEMORY_DIR="${1:?usage: export.sh <memory-dir>}"
REPO_ROOT="$(git rev-parse --show-toplevel)"
BRAIN="$REPO_ROOT/.claude/brain"
EXTRAS_CONF="$REPO_ROOT/.claude/brain-sync.conf"

[ -d "$MEMORY_DIR" ] || { echo "error: memory dir not found: $MEMORY_DIR" >&2; exit 1; }
[ -f "$MEMORY_DIR/MEMORY.md" ] || echo "warning: no MEMORY.md in $MEMORY_DIR (empty brain?)" >&2

rm -rf "$BRAIN"
mkdir -p "$BRAIN/extras"

# 1. Memory: verbatim copy of the auto-memory directory.
cp -R "$MEMORY_DIR/." "$BRAIN/memory/"
MEM_COUNT=$(find "$BRAIN/memory" -type f | wc -l | tr -d ' ')

# 2. Extras: tar each configured folder (small, excludes applied).
EXTRA_NAMES=""
if [ -f "$EXTRAS_CONF" ]; then
  while IFS='|' read -r name src dest excludes; do
    case "$name" in ''|\#*) continue ;; esac
    SRC_ABS="$REPO_ROOT/$src"
    [ -d "$SRC_ABS" ] || { echo "warning: extra '$name' source missing: $SRC_ABS — skipped" >&2; continue; }
    EXCL_ARGS=()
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

echo "brain exported → $BRAIN"
echo "  memory files : $MEM_COUNT"
echo "  extras       :$(echo "$EXTRA_NAMES" | sed 's/^$/ (none)/')"
echo "  bundle size  : $(du -sh "$BRAIN" | cut -f1)"
echo "next: the bundle contains personal memory notes."
echo "  PRIVATE repo → commit .claude/brain/ and push."
echo "  PUBLIC repo  → gitignore .claude/brain/ and transport it privately."
if git -C "$REPO_ROOT" check-ignore -q .claude/brain 2>/dev/null; then
  echo "  (.claude/brain is gitignored in this repo — it will NOT be committed.)"
fi
