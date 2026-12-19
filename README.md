# zsh

My zsh environment, version-controlled. One repo, one install command, snapshot-based rollback.

Stack: **plain zsh + [starship](https://starship.rs) + [znap](https://github.com/marlonrichert/zsh-snap)**. macOS / Apple Silicon.

## Install (fresh machine)

```sh
git clone <this-repo> ~/zsh && ~/zsh/bin/install.sh
exec zsh
```

`install.sh` snapshots the current config, installs Homebrew + everything in the `Brewfile`
(zsh, git, starship, fzf, ripgrep, eza, bat, fd, delta, hyperfine, Ghostty,
…), clones znap, copies the config into place (removing any stray pre-migration `~/.zshrc` —
the snapshot keeps a copy), runs `mise install` for the global runtimes, installs the uv and cargo tools with them, then runs `doctor.sh`. It's
idempotent — safe to re-run any time. Config is **copied**, not symlinked, so edits in this
repo only take effect after you re-run `install.sh`.

## Layout

```
home/      → ~/.zshenv, ~/.zprofile        (the only files placed in $HOME)
config/    → ~/.config/zsh/                 (.zshrc + .zshenv drivers and local-exports.zsh
             copied to the root; NN-*.zsh fragments copied into ~/.config/zsh/zsh.d/)
             config/tokens-map.yaml → managed section of ~/.config/tokens/map.yaml
starship/  → ~/.config/starship.toml
ghostty/   → ~/Library/Application Support/com.mitchellh.ghostty/config.ghostty
             (font, tabs, quick terminal; splits live in zellij / tuios)
zellij/    → ~/.config/zellij/config.kdl     (theme catppuccin-mocha, matching starship + Ghostty)
tuios/     → ~/.config/tuios/config.toml     (theme catppuccin_mocha, tiled, daemon)
mise/      → ~/.config/mise/config.toml    (global.toml: python/node/go/uv/rust at latest; `mise install` runs after the copy)
mani/      → ~/.config/mani/tasks.yaml     (global sync/create-work/pull-work/push-work/rebase-work/clean-work tasks; worktrees live in Work/Work-<workspace>-<slug>/<repo> and are grouped in Gita as <workspace>-<slug>; imported by
             each project's own mani.yaml)
Brewfile     provisioned tools/apps
bin/         install · update · snapshot · rollback · uninstall · doctor
snapshots/   timestamped backups (gitignored)
```

Everything under `~/.config/zsh/` is a plain copy of this repo. `install.sh` rebuilds
`~/.config/zsh/zsh.d/` from scratch every run ("pack and replace"), so a fragment you delete
from `config/` drops out on the next install — no dangling files left behind. Only
`99-local.zsh` and runtime artifacts survive at the `~/.config/zsh/` root.

`~/.zshenv` points zsh at `~/.config/zsh/`; `.zshrc` sources the `zsh.d/NN-*.zsh` fragments in
order, then `99-local.zsh`. To add config, drop a new numbered fragment in `config/` and re-run
`install.sh` — don't edit `.zshrc`.

## What the shell gives you

- **Plugins** (znap): zsh-autosuggestions (history + completion strategy),
  zsh-syntax-highlighting.
- **fzf keybindings**: `Ctrl-R` fuzzy history, `Ctrl-T` fuzzy file insert (ripgrep-listed,
  bat preview), `Alt-C` fuzzy cd (eza tree preview).
- **Modern CLI aliases** (guarded — fall back to classic tools when absent): `ls`/`ll`/`la`/
  `l`/`tree` → eza with icons, `cat` → bat. `find` is deliberately NOT aliased to fd
  (incompatible CLIs); use `fd` directly.
- **git**: delta as pager (syntax-highlighted diffs; configured in `~/.gitconfig`, outside
  this repo's snapshots).
- **Functions** (`config/80-functions.zsh`): `cheat` (quick reference for Ghostty/zellij/tuios
  keys, fzf keys, aliases, functions, the mani/gita workflow; `cheat keys|aliases|funcs|work`), `manigen` (clone repo URLs flat into
  the cwd, then generate/refresh `mani.yaml` from every git dir found there —
  run with no args to just rescan after a manual clone/init; skips `Work/`),
  `work-new <slug>` (fzf multi-select repos, then `mani run create-work --projects` on just those; re-run on an existing slug to add repos, already-added ones are hidden),
  `rename-tab`, `benchmark` (hyperfine with default warmup), `logit` (tee a command's
  output to `~/.cache/captures/*.md`, each line timestamped and labelled
  `[STDOUT]`/`[STDERR]` — self-prunes after 30 days; `logit -p` for the plain unlabelled
  merge, `logit -l` prints the newest path), `toggle-headroom` (flips
  `ANTHROPIC_BASE_URL`/`OPENAI_BASE_URL` for the whole shell to route through the
  local Headroom proxy, port from `$HEADROOM_PORT` default 8787; call again to
  unset), `claude` / `codex` (wrappers: check the proxy's `/readyz`, then route
  through it via `ANTHROPIC_BASE_URL` / `OPENAI_BASE_URL`; abort with `headroom
  install status` if the proxy is down — `HEADROOM_OFF=1` bypasses,
  `--version`/`--help` skip the check.
  `CLAUDE_TEAMS=1 claude` enables experimental agent teams), `claude` / `codex` / `agy`
  open in a new window of the tuios session `agent-<folder>` when launched from a plain terminal,
  and run in place inside tuios or zellij, in pipes, with `-p`/`--print`, or for subcommands
  like `mcp list` (`command claude` skips the wrappers), `bentopdf start|stop|update|status`
  (manages the `bentopdf-service` Docker container, port 3000; `start` creates
  it on first run with `--restart unless-stopped`, `update` pulls the latest
  image and recreates it), `tokens list|show NAME|set NAME|validate [NAME]` (view
  keychain-backed secrets from `~/.config/tokens/map.yaml` masked to their
  last 4 chars, print one in full, or set one via hidden prompt +
  `security add-generic-password`; `validate` runs each token's `validator` from the map and warns
  for tokens without one).
- **Multiplexers**: `zj [name]` (and bare `zellij`) runs `zellij attach --create` for general work,
  defaulting to session `zellij-<folder>`; bare `tuios` attaches to or creates `tuios-<folder>`.
  The folder is the git repo root's name (else the current dir's), with leading dots stripped
  (`.config` → `config`). They never nest: `tuios` refuses to open inside
  zellij and `zellij` (so `zj`) refuses inside tuios. Zed is provisioned as a cask, without managed settings.
- **Navigation**: zoxide (`z`/`zi`, `j` alias).

## Everyday commands

```sh
bin/install.sh           # apply changes (idempotent; installs missing, never upgrades)
bin/update.sh            # upgrade brew packages + mise runtimes + uv/cargo tools (see note below)
bin/doctor.sh            # health check
bin/snapshot.sh          # back up before risky edits
bin/rollback.sh <ts>     # restore a snapshot (bin/rollback.sh lists them; `latest` works too)
bin/uninstall.sh         # restore the most recent snapshot
```

`mise.toml` pins dev tools (pre-commit, shellcheck, shfmt) and wraps the above as tasks:
run `mise trust && mise install` once, then `mise tasks` to list. `mise run install|update|doctor|snapshot|rollback <ts>`
call the `bin/` scripts; `mise run syntax|lint|fmt-check|check|startup` are the verification helpers
(`check` = syntax + shellcheck + shfmt diff + `pre-commit run --all-files`; `mise run fmt` rewrites
`bin/*.sh` with shfmt). `config/60-tools.zsh` runs `mise activate zsh`, so pinned
tools and `[env]` load per directory in any repo with a mise config.
Global runtimes and toolchains (python, node, go, uv, rust) are listed in `mise/global.toml` at `latest`, installed as
`~/.config/mise/config.toml`; edit the repo file and re-run `install.sh` rather than `mise use -g`
(that edits the installed copy, which `doctor.sh` flags as drift). `~/.zshenv` puts mise's shims ahead of
Homebrew, so scripts and GUI-spawned shells get the same versions. uv and rust come only from mise
(not the Brewfile); `install.sh` installs them, `update.sh` moves them with `mise upgrade`.

## Pre-commit hooks

`.pre-commit-config.yaml` guards the repo: `zsh -n` on the config fragments, `bash -n` on
`bin/*.sh`, shellcheck and `shfmt -d` on `bin/*.sh`, detect-secrets (baseline: `.secrets.baseline`; audit new findings with `detect-secrets audit`), plus whitespace/EOF/merge-conflict checks. Activate once per clone:

```sh
pre-commit install        # wires .git/hooks/pre-commit; hooks then run on every commit
pre-commit run --all-files # run them on demand
```

The external `pre-commit-hooks` repo is pinned by `rev:` so everyone runs the same, reviewed
hook code (and a compromised upstream can't execute until you opt in). Bump that pin
**deliberately** — it's not part of `bin/update.sh`, since it changes code that runs in your
commit path and deserves a look before it lands:

```sh
pre-commit autoupdate     # rewrite rev: to the latest tags; review, then commit
```

## Machine-specific / secrets

Copy `config/99-local.zsh.example` to `~/.config/zsh/99-local.zsh`. It's gitignored and loads
last, so it overrides anything. Never put literal secrets or per-machine paths in tracked files.

Keychain-backed tokens: `~/.config/tokens/map.yaml` maps `ENV_NAME: keychain-service` (names only,
account is `$USER`), exported at shell start by `config/65-tokens.zsh`. Its `managed:` section is
rewritten from `config/tokens-map.yaml` on every install; put machine-specific entries under
`unmanaged:`, which install never touches (and which wins on a name clash). Entries are 2-space
indented: `NAME: service`, or nested `service:` plus an optional `validator:` (any shell command or
script, exit 0 = good, output hidden; the token is in its environment under its own name). Validators
run only on `tokens validate [NAME]`, never at shell start. The repo ships validators for
`HF_TOKEN` (HuggingFace `whoami-v2`) and `BWS_ACCESS_TOKEN` (`bws project list`); LocalStack has none
yet (no known non-interactive token check), so it only warns. Only that flat YAML subset is parsed.

`config/local-exports.zsh` **is** tracked — it holds only plain flags and dynamic lookups
(`docker context inspect`) that resolve at shell start, never a literal secret value.
`99-local.zsh` sources it (and an optional untracked `local-secrets.zsh`, if present). Add a new var
there only if the value is derived, not hardcoded; keychain-backed tokens go in the token map above;
anything else that can't be derived goes in the untracked `99-local.zsh` or `local-secrets.zsh`.

## Extras (versioned here, not installed)

Adjacent configs kept under version control that `install.sh` does **not** touch and never
copies into place:

- `extras/claude/GLOBAL_CLAUDE.md` — backup of my machine-global Claude Code rules
  (live source: `~/.claude/CLAUDE.md`; also a public
  [gist](https://gist.github.com/BaankeyBihari/f394e97eb10cfe17e031567205800517)). Snapshot
  only — it may lag the live file; edit `~/.claude/CLAUDE.md` and re-copy to resync.
