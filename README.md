# brain-sync — portable project brains for Claude Code

Claude Code keeps a per-project **auto-memory** (progress notes, your
preferences, project facts) at `~/.claude/projects/<path-key>/memory/` — on
one machine. Clone your repo on a laptop and Claude starts amnesiac: the code
travels, the brain doesn't. Same problem if your project leans on context that
lives *outside* the repo (an Obsidian design vault, research notes).

**brain-sync** packages that brain into a small, human-reviewable bundle
inside the repo (`.claude/brain/`), and restores it on any other machine.
Export → transport → import → Claude briefs you on exactly where the project
stands.

```
┌─ Machine A ────────────┐         ┌─ Machine B ────────────┐
│ ~/.claude/.../memory/ ─┼─export─→│                        │
│ ../design-vault/      ─┤    .claude/brain/ ──import─→ ~/.claude/.../memory/ │
└────────────────────────┘  (git or private transport)  ../design-vault/      │
                                   └────────────────────────┘
```

## Install

```
/plugin marketplace add nosherwan537/claude-brain-sync
/plugin install brain-sync@claude-brain-sync
```

## Use

On the source machine, inside your project:

```
/brain-sync:sync export
```

Claude bundles its memory (plus any configured extras) into `.claude/brain/`,
shows you a summary, and — depending on repo visibility — either commits it
(private repo) or gitignores it and helps you move it privately (public repo).

On the destination machine, once the bundle is in the clone:

```
/brain-sync:sync import
```

Existing memory is backed up first. Claude then reads the restored memory and
briefs you on where the project stands — the proof the brain arrived.

## Carrying context that lives outside the repo

Optional. Create `.claude/brain-sync.conf` in your project:

```
# name | source (relative to repo root) | dest (relative to repo root) | colon-separated tar excludes
vault|..|..|my-repo-folder:.obsidian/workspace.json:.DS_Store:.git:.trash
```

Each entry is tarred into the bundle on export and extracted to `dest` on
import (existing content is never overwritten unless you pass `--force`).
No conf file = memory only.

## Privacy — read this

The bundle contains **personal memory notes** in plain text.

- **Private repo:** committing `.claude/brain/` is the whole convenience —
  push ships the brain.
- **Public repo:** never commit it. The skill checks visibility, gitignores
  the bundle, and it travels by cloud drive / USB / scp / a private second
  repo instead. Import works the same either way.

## Design notes

- **Snapshot, not merge.** Work on one machine at a time: export → transport
  → import. Import replaces the destination's memory (after backing it up to
  `memory-backup-<timestamp>/`).
- **No magic paths.** Each machine's Claude passes its *own* memory directory
  (it knows it from its system prompt); the scripts never guess.
- **Reviewable.** The bundle is plain files + tarballs with a `manifest.json`
  and a `snapshot.txt` of the repo state at export time — you can read
  everything before it travels.
- **Dependency-light.** bash + tar + git. macOS, Linux, Windows Git Bash.

## License

MIT
