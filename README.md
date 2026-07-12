# brain-sync — portable project brains for Claude Code

Claude Code keeps a per-project **auto-memory** (progress notes, your
preferences, project facts) at `~/.claude/projects/<path-key>/memory/` — on
one machine. Clone your repo on a laptop and Claude starts amnesiac: the code
travels, the brain doesn't. Same problem if your project leans on context that
lives *outside* the repo (an Obsidian design vault, research notes).

**brain-sync** packages that brain into a small, human-reviewable bundle and
carries it through one **global private repo** you set up once — reused by
every project, on every machine, forever after. It works identically whether
your project repo is private or public, because the bundle never touches the
project repo at all.

```
one-time:  create a private "carrier" repo  →  setup-carrier.sh <url>

┌─ Machine A ────────────┐                    ┌─ Machine B ────────────┐
│ ~/.claude/.../memory/ ─┼─export─┐   ┌─import─┼→ ~/.claude/.../memory/ │
│ ../design-vault/      ─┤        ↓   ↑        ├─ ../design-vault/      │
└─────────────────────────┘  [ private carrier repo, one   └─────────────────────────┘
                                subfolder per project key ]
```

## Install

```
/plugin marketplace add nosherwan537/claude-brain-sync
/plugin install brain-sync@claude-brain-sync
```

## Set up your carrier repo (once, ever)

Create one private repo (GitHub, GitLab, wherever) dedicated to carrying
brain-sync bundles — nothing else should live in it. Then, in any Claude Code
session:

```
/brain-sync:sync
```

and tell Claude to set up the carrier with your repo's URL. Under the hood
this just runs `scripts/setup-carrier.sh <url>` once. Do this again on any
other machine you want to sync to (same URL) — that's the only per-machine
step, needed just so each machine has its own git credentials for the repo.

## Use

On the source machine, inside any project:

```
/brain-sync:sync export
```

Claude bundles its memory (plus any configured extras) and pushes it to your
carrier repo, under a subfolder keyed to this project. No repo-visibility
decisions to make — it never touches the project repo.

On the destination machine, inside a clone of the same project:

```
/brain-sync:sync import
```

Claude pulls the carrier repo, finds this project's bundle automatically, and
restores it. Existing memory is backed up first. Claude then reads the
restored memory and briefs you on where the project stands — the proof the
brain arrived.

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

The carrier repo accumulates **personal memory notes in plain text** for
every project you sync, across all of them. It must stay private — this is
true regardless of whether any individual project's own repo is public.

## Design notes

- **Snapshot, not merge.** Work on one machine at a time: export → transport
  → import. Import replaces the destination's memory (after backing it up to
  `memory-backup-<timestamp>/`).
- **No magic paths.** Each machine's Claude passes its *own* memory directory
  (it knows it from its system prompt); the scripts never guess.
- **Project keying is automatic.** Each project's bundle lives in a carrier
  subfolder named from its git remote URL (or folder name if there's no
  remote) — export and import always agree on the key without you specifying
  anything, and two different projects can't collide.
- **Carrier config is global, not per-project.** `~/.claude/brain-sync/config`
  holds the one carrier repo URL; `~/.claude/brain-sync/carrier/` is a local
  clone kept up to date on every export/import.
- **Reviewable.** The bundle is plain files + tarballs with a `manifest.json`
  and a `snapshot.txt` of the repo state at export time — you can read
  everything before it travels.
- **Dependency-light.** bash + tar + git. macOS, Linux, Windows Git Bash.

## License

MIT
