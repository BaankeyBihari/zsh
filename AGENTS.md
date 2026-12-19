# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this repo is

The single source of truth for the user's zsh environment on macOS (Apple Silicon).
Goal: a fresh machine becomes fully provisioned by running one script, every change is
snapshot-protected, and rollback is always one command away. **All shell config is edited
here and applied via `bin/install.sh` — never edited directly in `$HOME` or `~/.config/zsh/`.**

Stack: plain zsh + **starship** (prompt) + **znap** (plugin manager, loading
zsh-autosuggestions + zsh-syntax-highlighting). No Oh My Zsh. fzf drives Ctrl-R/Ctrl-T/Alt-C
(wired in `config/60-tools.zsh`); modern CLI replacements (eza, bat, ripgrep, fd, delta) are
provisioned via the Brewfile with guarded aliases in `config/70-aliases.zsh`.
Multiplexers: **zellij** (`zj` / bare `zellij` = `zellij attach --create zellij-<folder>`) and **tuios**
(bare `tuios` = `tuios attach tuios-<folder> -c`). They are siblings,
never nested: the `tuios` function refuses to open inside zellij and the `zellij` function (so `zj`) refuses inside tuios.
Agent CLIs (claude, codex, agy) open in tuios from a plain terminal and run in place inside
tuios or zellij. No tmux.

## Load model

zsh always reads `~/.zshenv` first. Ours is the only file placed in `$HOME` proper; it sets
`ZDOTDIR=$XDG_CONFIG_HOME/zsh` and runs `brew shellenv`, so every other config file lives
under `~/.config/zsh/`. Source order:

1. `~/.zshenv` (→ `home/zshenv`) — XDG paths, `ZDOTDIR`, Homebrew PATH, mise shims ahead of it. Runs for **every** shell.
2. `~/.zprofile` (→ `home/zprofile`) — login shells; intentionally minimal.
3. `$ZDOTDIR/.zshenv` (→ `config/.zshenv`) — the granted `assume` alias; runs for every shell.
4. `$ZDOTDIR/.zshrc` (→ `config/.zshrc`) — interactive driver. It sources the `NN-*.zsh`
   fragments from `$ZDOTDIR/zsh.d/` **in lexical filename order**, then `99-local.zsh` if present.

The fragments (`config/00-env.zsh` … `config/90-prompt.zsh`) own all real config:
env → path → options → znap → plugins → completions → tools → aliases → functions → prompt.
`install.sh` copies them into `~/.config/zsh/zsh.d/`. `99-local.zsh` (gitignored)
sits at the `~/.config/zsh/` root — outside `zsh.d/`, so an install never purges it — and is the
last-loaded, machine-specific override layer. It sources `local-exports.zsh` (also installed to
the root, but tracked in the repo as `config/local-exports.zsh`), which holds env vars whose
*values* are derived at shell start (`docker context inspect`) or are plain flags, rather than hardcoded —
safe to commit since no literal secret ever lands in the file. Keychain-backed tokens are
the exception to that file: `config/65-tokens.zsh` exports them from `~/.config/tokens/map.yaml`
(`ENV_NAME: keychain service`, names only). The map has a `managed:` section that `install.sh`
rewrites from `config/tokens-map.yaml` and an `unmanaged:` section (and anything after it) that
is the user's and is preserved byte-for-byte; `unmanaged` wins on a name clash. An entry may carry
a `validator:` (shell command/script) that `tokens validate` runs; it never runs at shell start.

## How everything maps to the repo

| You want to change…              | Edit…                                  |
| -------------------------------- | -------------------------------------- |
| A new behaviour/setting          | a new `config/NN-name.zsh` fragment    |
| A plugin                         | `config/40-plugins.zsh` (`znap source …`) |
| An alias / function              | `config/70-aliases.zsh` / `80-functions.zsh` |
| The prompt                       | `starship/starship.toml`               |
| Ghostty font / keybinds          | `ghostty/config.ghostty` (pick a theme with `ghostty +list-themes`) |
| zellij theme / keybinds / plugins | `zellij/config.kdl` (installed to `~/.config/zellij/config.kdl`) |
| tuios theme / startup            | `tuios/config.toml` (installed to `~/.config/tuios/config.toml`; not `tuios config edit`) |
| A provisioned tool/app           | `Brewfile`                             |
| A dev tool / `mise run` task     | `mise.toml`                            |
| A global runtime/toolchain (python/node/go/uv/rust) | `mise/global.toml` (installed to `~/.config/mise/config.toml`; not `mise use -g`) |
| Global `mani` tasks (sync, create/pull/push/rebase/clean-work) | `mani/tasks.yaml`                |
| The `$HOME` stub or `ZDOTDIR`    | `home/zshenv`                          |
| A derived value (`docker context`) or plain flag | `config/local-exports.zsh` (tracked — no literal secrets) |
| A keychain-backed env var (provisioned) | `config/tokens-map.yaml` (`managed:` section; installed to `~/.config/tokens/map.yaml`) |
| A keychain-backed env var (this machine only) | `~/.config/tokens/map.yaml` `unmanaged:` section (never overwritten) |
| A literal secret / hardcoded machine-specific value | `~/.config/zsh/99-local.zsh` (never committed) |

Config is **copied, not symlinked**: `install.sh` copies the driver/stub files into place and
rebuilds `~/.config/zsh/zsh.d/` from scratch each run (deleting a fragment from `config/` drops
it from `zsh.d/` on the next install). `~/.config/zsh/` is always a real directory; `99-local.zsh`
and runtime artifacts live at its root, outside the purged `zsh.d/`. Tradeoff: an edit in this
repo does not take effect until `install.sh` re-runs — `doctor.sh` reports any drift.

## Commands

```sh
bin/install.sh              # apply repo state — snapshot → brew → znap → copy config → mise install → uv/cargo tools → doctor. Idempotent.
bin/install.sh --no-brew    # config copy only (skip Homebrew + Brewfile + mise install)
bin/update.sh               # upgrade installed packages — snapshot → brew update/upgrade → bundle → mise upgrade → uv tool upgrade → cargo tool upgrade → doctor.
bin/update.sh --greedy      # also upgrade self-updating casks; --no-cleanup keeps old versions
bin/snapshot.sh             # manual snapshot before risky edits; prints the timestamp
bin/rollback.sh             # list snapshots
bin/rollback.sh <ts>        # restore a snapshot (or `latest`)
bin/uninstall.sh            # = rollback.sh latest
bin/doctor.sh               # health check: managed-copy drift/stale/missing, tools, znap, startup time. Exit 0 = healthy.
```

`mise.toml` pins dev tools (pre-commit, shellcheck, shfmt) and wraps the commands above as
`mise run <task>` (`mise tasks` lists them): `install`, `update`, `doctor`, `snapshot`,
`rollback <ts>`, plus `syntax`, `lint`, `fmt` (shfmt -w), `check` (syntax + shellcheck + `fmt-check` + pre-commit), `startup`.
`bin/*.sh` stay the source of truth. `config/60-tools.zsh` runs `mise activate zsh`, so bare pinned tools resolve per
directory in every repo that has a mise config (adds ~1 subprocess to startup).

Verification helpers:

```sh
zsh -n config/NN-name.zsh           # syntax-check a fragment without sourcing it
time zsh -i -c exit                 # interactive startup time (watch for regressions)
ZDOTDIR=~/.config/zsh zsh -i -c 'alias ll; command -v starship'   # smoke-test a real shell
```

## Working rules for Claude

- **Never edit `$HOME` or `~/.config/zsh/` directly.** They are managed copies, rebuilt from
  the repo. Edit the repo, then run `bin/install.sh` — edits do NOT take effect until it re-runs.
  A hand-edit to an installed copy is drift: `doctor.sh` flags it and the next install clobbers it.
- **`install.sh` snapshots before doing anything.** For edits applied by hand outside the
  installer, run `bin/snapshot.sh` first so rollback stays possible.
- **`install.sh` provisions, `update.sh` upgrades — keep them separate.** `install.sh` only
  installs what's missing (so it stays fast and deterministic); use `bin/update.sh` to pull
  newer versions of brew packages, mise runtimes + uv/cargo tools. Caveat: snapshots capture **config only**, so
  `rollback.sh` does NOT undo a package upgrade — recover a bad brew upgrade with brew itself
  (`brew install foo@<version>`), not rollback.
- **Add behaviour as a new `NN-*.zsh` fragment** — do not extend `config/.zshrc`'s loader.
  Pick the prefix by category (see the load-order list above); files load in lexical order, so
  `zsh-syntax-highlighting` must stay last in `40-plugins.zsh`.
- **After any change, run `bin/doctor.sh`** and check `time zsh -i -c exit` hasn't regressed.
- **Smoke-test aliases/functions with representative arguments, not just bare invocations.**
  A bare `tree` passed while `tree bin/` was broken: eza flags with optional values
  (`--icons`, `--classify`) swallow an adjacent path unless pinned with `=auto`. Test each
  new alias/function at least once with a trailing path/argument.
- **Heavy/optional tooling stays lazy or out entirely** so it doesn't tax startup. Prefer
  sourcing static files (fzf keybindings) over `eval "$(tool init)"` subprocesses where an
  option exists.
- **`claude` and `codex` are guarded Headroom wrappers.** They require the local proxy to
  pass `/readyz`, then set the provider-specific base URL for that process. Set
  `HEADROOM_OFF=1` to skip the proxy; help and version calls stay direct.
  `CLAUDE_TEAMS=1 claude` enables experimental teams for that process.
- **claude, codex and agy open in tuios from a plain terminal.** On a TTY, outside tuios and
  zellij, an interactive call opens a new window in the tuios session `agent-<folder>`,
  creating it if missing (a fresh session's default shell window is closed once the agent
  window is up), then attaches. The window runs
  the absolute binary with the Headroom env already set, so it never re-enters the wrapper.
  They run in place inside tuios (`TUIOS_ENV=1`) or zellij, without a TTY, with
  `-p`/`--print`/`--prompt`, or when the first argument is a subcommand (`mcp`, `exec`, …;
  only `resume`/`fork`, flags and multi-word prompts count as interactive).
  `command claude …` skips every wrapper.
- **Folder-named sessions.** `_session_name <prefix>` builds `<prefix>-<folder>`: folder is the
  git toplevel's basename (else `$PWD`'s), leading dots stripped, other characters outside
  `[A-Za-z0-9_-]` turned into `-`, `root` when nothing is left. Prefixes: `agent-` (claude/codex/agy),
  `tuios-` (bare `tuios`), `zellij-` (bare `zellij`, `zj` without a name). Repos with the same
  basename share a session.
- **zellij and tuios never nest.** `tuios` (bare, `new`, `attach`) refuses while `$ZELLIJ`
  is set; `zellij` (bare, session/layout flags, `attach`, `watch`, `options`, `terminal`, so also
  `zj`) refuses while `TUIOS_ENV=1`. Other subcommands of both pass through.
  Test: `zsh -f tests/agent-launch.zsh`.
- **Some tool config lives outside this repo's substrate**: delta is wired as git pager via
  `git config --global` (`~/.gitconfig`) — not snapshot-protected; undo with
  `git config --global --unset`.
- **Docs ship with the change.** If a change alters anything CLAUDE.md or README.md
  describes — commands/flags, fragments, provisioned tools, functions/aliases, invariants,
  the load model — update both files in the same commit. Nothing automated checks docs
  (doctor/pre-commit only verify code), so drift is caught only here.
- **Keep `cheat` in sync.** Whenever a function or alias is added, renamed, removed, or its
  usage/subcommands/flags change, update the `cheat` text in `config/80-functions.zsh` (the
  `keys`/`aliases`/`funcs` sections) in the same commit. It is static text, so nothing flags a
  stale entry. Check it by running `cheat` after `bin/install.sh`.
- The canonical "I broke it" loop: `bin/rollback.sh <prev-ts>` → fix repo → `bin/install.sh`.

## Invariants

- `~/.zshenv` + `~/.zprofile` are the only managed files in `$HOME`; everything else is gated
  through `ZDOTDIR`. Enforced: `install.sh` deletes a legacy `~/.zshrc` (the run's snapshot
  keeps a copy; skipped under `--no-snapshot`), and `doctor.sh` fails while one is present.
- Every managed copy under `~/.config/zsh/` (and the `$HOME`/starship stubs) matches its repo
  source byte-for-byte, and `zsh.d/` holds exactly the current `config/[0-9][0-9]-*.zsh` set.
  `bin/doctor.sh` is authoritative and flags drift, plus any stale (dropped from the repo) or
  missing fragment. Exception: `~/.config/tokens/map.yaml` — only its `managed:` section must
  match the repo; the `unmanaged:` section is user-owned and never flagged or overwritten.
- `snapshots/` is gitignored and is the rollback substrate — it works even if git history is
  unavailable. Each snapshot carries a `manifest.json` (origin paths, sha256, repo HEAD).

## Do not commit

`.zsh_history`, `.zsh_sessions/`, `99-local.zsh` / `*.local.zsh`, any literal secret, and any
hardcoded machine-specific PATH. The `99-local.zsh` escape hatch (see `config/99-local.zsh.example`)
exists precisely so these never enter the repo. `config/local-exports.zsh` is the one exception:
it's tracked, but only ever holds flags and lookup commands (`docker context inspect`), never a
literal value — if a var can't be expressed as a derived lookup, it belongs in `99-local.zsh` instead.
`config/tokens-map.yaml` is likewise tracked but holds only env-var and keychain-service *names*.

## Extras (not repo config)

`extras/claude/GLOBAL_CLAUDE.md` is a backup of the user's machine-global Claude Code rules
(live source `~/.claude/CLAUDE.md`, also a public gist). It is **not** part of this repo's
machinery: not symlinked, not touched by `bin/install.sh`, and may lag the live file. The
global rules still apply via the live file, as in any repo — this copy is just the archive.

## Platform assumptions

macOS + Apple Silicon (`/opt/homebrew`). Python tooling is uv (pyenv and fnm sunset in
2026-09, conda in 2026-07). Language runtimes and toolchains (python, node, go, uv, rust) come from mise (`mise/global.toml`,
all at `latest`), not the Brewfile; `install.sh` runs the uv/cargo tool installs after `mise install`. Porting to Intel/Linux means generalizing the `brew shellenv` paths in
`home/zshenv`.
