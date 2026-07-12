---
description: >-
  Move Claude's whole "brain" for this project between machines — auto-memory
  plus any extra context folders (design vaults, notes) that live outside the
  repo. Uses one global private carrier repo (set up once, ever) so it works
  the same way whether the project repo is private or public. Run
  "/brain-sync:sync export" on the source machine, "/brain-sync:sync import"
  on the destination. Invoke for "export brain", "import brain", "sync
  context to my other machine", "brain share", "move this project's context",
  "set up brain-sync carrier".
---

# Brain Sync — portable project brain

Everything durable Claude knows about a project lives in files:

| What | Where | How it travels |
|---|---|---|
| Code, CLAUDE.md, agents, skills | the git repo | `git clone` (free) |
| Auto-memory (progress, style, facts) | `~/.claude/projects/<path-key>/memory/` | **this skill** |
| Extra context (design vault, notes, docs outside the repo) | configured per project | **this skill** |

Memory and extras travel through one **global private carrier repo** — set up
once, ever, reused by every project on every machine after that. The carrier
repo is never the project repo, so this works identically for private and
public projects; nothing project-specific ever needs a visibility check.

Inside the carrier repo, each project gets its own subfolder, keyed off its
git remote (stable across machines) or folder name if there's no remote. Two
different projects can never collide or overwrite each other.

## One-time setup (first machine, ever)

Only needed once per user, not once per project or per machine:

1. Ask the user to create one **private** repo (any host with git — GitHub,
   GitLab, etc.) dedicated to carrying brain-sync bundles. Nothing else should
   live in it.
2. Run:
   ```bash
   bash "${CLAUDE_PLUGIN_ROOT}/scripts/setup-carrier.sh" "<carrier-repo-git-url>"
   ```
   This writes `~/.claude/brain-sync/config` and verifies push/pull access.
3. On every other machine the user wants to sync to, run the **same** command
   with the **same** URL — this is the only step that repeats per machine, and
   only because each machine needs its own credentials/SSH key set up for
   that private repo.

If `export` or `import` is run before this exists, the script fails fast with
this exact instruction — surface it to the user and offer to run it once they
give you a repo URL. Do not guess or invent a repo URL yourself.

## Export (source machine)

1. Find your own memory directory — it is listed in your system prompt
   ("You have a persistent file-based memory at ..."). Never guess another
   machine's path.
2. Run:
   ```bash
   bash "${CLAUDE_PLUGIN_ROOT}/scripts/export.sh" "<your memory dir>"
   ```
   This pulls the latest carrier state, writes this project's bundle into its
   keyed subfolder, and commits + pushes to the carrier repo automatically.
3. Review the printed summary (file counts, bundle size — should be small;
   investigate anything over ~20 MB). No repo-visibility check is needed here
   anymore — the bundle never touches the project repo.

## Import (destination machine)

1. Find your own memory directory (system prompt, as above). Run:
   ```bash
   bash "${CLAUDE_PLUGIN_ROOT}/scripts/import.sh" "<your memory dir>"
   ```
   This pulls the carrier repo, finds this project's subfolder (same keying
   as export — matched automatically via git remote or folder name), and
   restores it.
   - Existing memory is backed up to a sibling `memory-backup-<timestamp>/`
     before being replaced.
   - Extras are extracted to their recorded destinations (paths relative to
     the repo root, so `..` means the repo's parent). If content already
     exists there, the script skips it — re-run with `--force` to overwrite.
2. **Rehydrate:** read the restored `MEMORY.md` and every memory file it
   indexes, then tell the user where the project stands (current phase,
   resume point, pending steps) — prove the brain arrived.
3. Sanity-check any extras landed where the project's docs expect them.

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

## Privacy

The carrier repo holds **personal memory notes in plain text** for every
project the user syncs. It must stay private — remind the user of this at
setup time, and never suggest making it public.

## Round-tripping

This is a snapshot carrier, not a merge tool. Work on one machine at a time:
export → import. The export always reflects the source machine's current
memory; importing replaces (with backup) the destination's.
