#!/usr/bin/env bash
# brain-sync setup-carrier — one-time, ever: point brain-sync at your private
# carrier repo. Every future project's export/import reuses it automatically.
# Usage: setup-carrier.sh <private-repo-git-url>
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=common.sh
. "$HERE/common.sh"

URL="${1:?usage: setup-carrier.sh <private-repo-git-url>}"

mkdir -p "$BRAIN_SYNC_HOME"
printf 'CARRIER_REPO=%s\n' "$URL" > "$CONFIG_FILE"
echo "carrier configured → $CONFIG_FILE"

echo "verifying access..."
ensure_carrier_clone "$URL"
echo "ok — carrier repo reachable, ready at $CARRIER_CLONE"
echo "every future project's export/import will use this automatically."
