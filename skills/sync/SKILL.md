---
description: >-
  Move Claude's whole "brain" for this project between machines — auto-memory
  plus any extra context folders (design vaults, notes) that live outside the
  repo. Run "/brain-sync:sync export" on the source machine (bundles everything
  into .claude/brain/), transport the bundle (git if the repo is private,
  otherwise any private channel), and "/brain-sync:sync import" on the
  destination (restores memory into that machine's Claude memory dir and
  materializes the extras). Invoke for "export brain", "import brain", "sync
  context to my other machine", "brain share", "move this project's context".
---

# Brain Sync — portable project brain

Everything durable Claude knows about a project lives in files:

| What | Where | How it travels |
|---|---|---|
| Code, CLAUDE.md, agents, skills | the git repo | `git clone` (free) |
| Auto-memory (progress, style, facts) | `~/.claude/projects/<path-key>/memory/` | **this skill** → `.claude/brain/memory/` |
| Extra context (design vault, notes, docs outside the repo) | configured per project | **this skill** → `.claude/brain/extras/*.tgz` |

The bundle lands in `.claude/brain/` inside the project repo. How it travels
depends on repo visibility — see **Transport & privacy** below. On the other
machine: get the bundle in place → `/brain-sync:sync import` → done.

## Export (source machine)

1. Find your own memory directory — it is listed in your system prompt
   ("You have a persistent file-based memory at ..."). Never guess another
   machine's path.
2. Run:
   ```bash
   bash "${CLAUDE_PLUGIN_ROOT}/scripts/export.sh" "<your memory dir>"
   ```
3. Review the printed summary (file counts, bundle size — should be small;
   investigate anything over ~20 MB).
4. **Transport & privacy check (required):** the bundle contains personal
   memory notes. Determine repo visibility before recommending a commit —
   `gh repo view --json visibility -q .visibility` if `gh` exists, otherwise
   check the remote URL with the user.
   - **Private repo:** commit `.claude/brain/` and push (confirm with the user
     first). An export overwrites the previous bundle — the brain in git is
     always "latest snapshot", and git history keeps the old ones.
   - **Public repo (or unsure):** do NOT commit. Add `.claude/brain/` to
     `.gitignore` if it isn't already, and transport the folder privately
     (cloud drive, AirDrop, USB, scp, or a small private second repo).
     Remember: once pushed to a public repo, history-scrubbing is painful —
     prevention is the whole game.

## Import (destination machine)

1. Get the bundle into the clone at `.claude/brain/` (via `git pull` for
   private repos, or by copying it in from the private transport).
2. Find your own memory directory (system prompt, as above). Run:
   ```bash
   bash "${CLAUDE_PLUGIN_ROOT}/scripts/import.sh" "<your memory dir>"
   ```
   - Existing memory is backed up to a sibling `memory-backup-<timestamp>/`
     before being replaced.
   - Extras are extracted to their recorded destinations (paths relative to
     the repo root, so `..` means the repo's parent). If content already
     exists there, the script skips it — re-run with `--force` to overwrite.
3. **Rehydrate:** read the restored `MEMORY.md` and every memory file it
   indexes, then tell the user where the project stands (current phase,
   resume point, pending steps) — prove the brain arrived.
4. Sanity-check any extras landed where the project's docs expect them.

## Per-project configuration (extras)

By default only auto-memory is bundled. To carry extra folders (e.g. an
Obsidian design vault living next to the repo), create
`.claude/brain-sync.conf` in the project repo, one entry per line:

```
# name | source (relative to repo root) | dest (relative to repo root) | colon-separated tar excludes
vault|..|..|my-repo-folder:.obsidian/workspace.json:.DS_Store:.git:.trash
```

If the source is a parent of the repo itself, exclude the repo's folder name
(it travels via git already). No conf file = no extras, which is correct for
self-contained repos.

## Round-tripping

This is a snapshot carrier, not a merge tool. Work on one machine at a time:
export → transport → import. The export always reflects the source machine's
current memory; importing replaces (with backup) the destination's.
