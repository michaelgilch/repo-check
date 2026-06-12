# repo-check

Reports local git repos that are out of sync — uncommitted, staged, untracked,
in conflict, ahead/behind upstream, on a detached HEAD, missing an upstream, or
carrying stashes.

This is a **standalone, desktop-agnostic tool**. It prints a human report (or
JSON) and writes `report.json` to its state dir. It knows nothing about any
notifier. Notifications are a separate concern — see [Integration](#integration).

## What it checks

For every discovered repo it reports, compactly:

| Symbol | Meaning                         |
|--------|---------------------------------|
| `+N`   | staged, not committed           |
| `~N`   | modified, not staged            |
| `?N`   | untracked files                 |
| `!N`   | merge conflicts / unmerged      |
| `↑N`   | commits ahead of upstream       |
| `↓N`   | commits behind upstream         |
| `⚑N`   | stash entries                   |
| `detached` / `no-upstream` | special states  |

## Install

```bash
~/git/repo-check/install.sh
```

Symlinks `repo-check` onto your PATH and seeds
`~/.config/repo-check/config.toml`. Installs nothing desktop-specific.

## Configure

Edit `~/.config/repo-check/config.toml`:

- `scan_dirs` — where to find repos, one mixed list: a **directory of repos** is
  scanned recursively (descent stops at each repo), while an entry that **is a
  repo** is added directly and not traversed. Each entry is classified by what
  it is, so parent dirs and individual repos can share the list.
- `exclude` — paths/globs to skip.
- `[fetch]` — network politeness (see below).

## Use

Working-tree status (staged/unstaged/untracked/conflicts) is local and instant.
Only ahead/behind needs the network, so the two are split into separate
commands:

```bash
repo-check run            # local status only — INSTANT, no network (default)
repo-check fetch          # refresh remote refs first (throttled), then report
repo-check fetch dotfiles # refresh just one repo, by name…
repo-check fetch .        # …or by path (handy from inside the repo)
repo-check run --json     # machine-readable report on stdout
repo-check run --all      # include clean repos
repo-check list           # list discovered repos
```

`run` still reports ahead/behind, using the last-known remote refs — so it's
the right command for manual checks and anything that reads often (menus,
prompts). Run `fetch` (typically on a timer) when you want that remote data
refreshed. Both write `report.json`.

`fetch` takes optional repo targets (paths or names, several allowed) and then
refreshes only those — the report still covers every discovered repo, with the
rest keeping their last-known remote data. A target that matches nothing is an
error before any network traffic.

## Output contract: `report.json`

Every run writes `~/.local/state/repo-check/report.json` (override the dir
with `$REPO_CHECK_STATE`). This is the stable interface other tools consume:

```json
{
  "summary": {
    "total": 3, "dirty": 1, "clean": 2,
    "generated_at": "2026-06-08T19:03:00-04:00",
    "fetched_at": "2026-06-08T00:10:00-04:00",
    "fetched": false
  },
  "repos": [
    {
      "name": "repo-check", "path": "/home/you/git/repo-check",
      "dirty": true,
      "short": "~7 ?2 ↑1", "branch": "main", "upstream": "origin/main",
      "staged": 0, "unstaged": 7, "untracked": 2, "conflicts": 0,
      "ahead": 1, "behind": 0, "stash": 0,
      "fetched_at": "2026-06-08T00:10:00-04:00",
      "detached": false, "no_commits": false, "notes": [], "error": null
    }
  ]
}
```

- `dirty` is true for any repo that isn't fully in sync; `short` is a compact
  human summary of what's off. Mapping these to colours/icons is the consumer's
  job, not the tool's.
- `generated_at` is when this report was produced; `summary.fetched_at` is when
  ahead/behind data was last refreshed for **all** repos (carried forward
  across `run`s and targeted fetches, updated by a full `fetch`). Consumers can
  show "remote data as of …".
- Each repo's own `fetched_at` is when **that repo's** remote data was last
  refreshed — a targeted `repo-check fetch <repo>` advances only this. `null`
  means never (or the fetch failed and nothing fresher is known).

## Why it won't flood a git server

Only `fetch` touches the network, and it's deliberately gentle:

- **Sequential** — never parallel.
- `fetch.delay` + `fetch.jitter` — a small randomised sleep between fetches.
  This is the rate lever; an `N`-repos fetch takes at least ~`N ×` this.
  (A single targeted fetch sleeps not at all.)
- `fetch.timeout` — a hanging remote is skipped, not retried.
- `run` does **zero** network — use it for everything that doesn't need fresh
  ahead/behind.

## Scheduling

For journal-only scheduled checks, copy `systemd/repo-check.service.example`
(it runs `repo-check fetch`) to `~/.config/systemd/user/repo-check.service`,
add a matching `.timer`, and `systemctl --user enable --now repo-check.timer`.
The timer is the natural place for `fetch` — the throttled run happens
unattended, while your manual `run`s stay instant.

## Integration

Notification/UI lives **outside this repo**, consuming `report.json`. On
Michael's Arch/i3 setup that's in `~/dotfiles`:

- `bin/repo-check-alert` — reads `report.json`, maps the dirty repos to a
  colour, and sets/clears a polybar alert. The **only** tool↔desktop bridge.
- `bin/repo-check-menu` / `bin/repo-check-popup` — jgmenu listing dirty
  repos (read from `report.json`); selecting one opens kitty there, and a
  "Refresh repo" submenu runs `repo-check fetch <repo>` for a single entry.
- `systemd/user/repo-check.{service,timer}` — timer that runs
  `repo-check fetch`; the alert re-derives from `report.json` afterwards.

The dependency points one way: dotfiles → tool. Swapping polybar for dunst,
email, etc. means writing a different consumer of `report.json` and changing
nothing here.
