#!/bin/zsh -f
# Run with zsh -f tests/tmux-launch.zsh. All sessions use a private socket.
set -e
source "${0:A:h:h}/config/80-functions.zsh"
fixture=$(mktemp -d)
fixture=${fixture:A}
socket=$fixture/tmux.sock
trap 'command tmux -S "$socket" kill-server 2>/dev/null || true; rm -rf -- "$fixture"' EXIT
export SHELL=/bin/sh TMPDIR="$fixture" HEADROOM_PORT=9876
unset TMUX HERDR_ENV HEADROOM_OFF CLAUDE_TEAMS

fail() { print -ru2 -- "FAIL: $*"; exit 1; }
tmux() {
  case "$1" in
    attach-session|switch-client) print -r -- "$*" > "$fixture/client" ;;
    *) command tmux -S "$socket" -f /dev/null "$@" ;;
  esac
}
# Drive a particular selection and save the exact menu offered to the user.
fzf() {
  command cat > "$fixture/menu"
  [[ "$choice" != cancel ]] || return 130
  awk -F '\t' -v label="$choice" '$2 == label {print; found=1; exit} END {exit !found}' "$fixture/menu"
}
menu_has() { command grep -Fq -- "$1" "$fixture/menu"; }
sessions() { tmux list-sessions -F '#{session_id}'; }

repo="$fixture/main checkout"
work="$fixture/linked"
git init -q "$repo"
git -C "$repo" -c user.name=Test -c user.email=test@example.org -c commit.gpgsign=false commit -qm initial --allow-empty
git -C "$repo" worktree add -q --detach "$work"
git clone -q "$repo" "$fixture/clone"
mkdir -p "$work/src" "$repo/src" "$fixture/plain/a" "$fixture/plain/b"
cd "$work/src"
choice=cancel
tmux-pick
first=$(sessions)
[[ "$(tmux display-message -p -t "$first:" '#{session_path}')" == "$work" ]] || fail 'new session worktree root'
[[ "$(<"$fixture/client")" == "attach-session -t $first" ]] || fail 'attach on creation'
tmux rename-session -t "$first" 'work shell'
cd "$repo/src"
tmux-pick && fail 'cancel returned success'
[[ "$(sessions)" == "$first" ]] && menu_has 'New session' && menu_has 'work shell' || fail 'single match plus New session'
main_id=$(tmux new-session -dP -F '#{session_id}' -s codex-legacy -c "$repo")
tmux new-session -d -s manual -c "$repo/src"
tmux new-session -d -s separate-clone -c "$fixture/clone"
tmux send-keys -t "$main_id:" "cd /" Enter
choice=codex-legacy
cd "$work/src"
TMUX=inside tmux-pick
[[ "$(<"$fixture/client")" == "switch-client -t $main_id" ]] || fail 'switch to existing session'
menu_has "$repo/src" && menu_has "$work" && menu_has 'codex-legacy' || fail 'cross-worktree discovery'
if menu_has separate-clone; then fail 'included separate clone'; fi
choice='New session'
tmux-pick
read -r _ _ new_id < "$fixture/client"
[[ "$new_id" != "$first" && "$(tmux display-message -p -t "$new_id:" '#{session_path}')" == "$work" ]] || fail 'explicit new session'

cd "$repo/src"
_tmux_attach_or_run codex 'exit 99'
[[ "$(<"$fixture/client")" == "attach-session -t $main_id" ]] || fail 'same-tool resume'
cd "$fixture/plain/a"
tmux-pick
plain=$(<"$fixture/client")
cd "$fixture/plain/b"
tmux-pick
[[ "$(<"$fixture/client")" != "$plain" ]] || fail 'non-Git folders merged'

mkdir "$fixture/bin"
for agent in claude codex agy; do
  cat > "$fixture/bin/$agent" <<'SH'
#!/bin/sh
printf '%s\n' "${ANTHROPIC_BASE_URL:-}" "${OPENAI_BASE_URL:-}" "${CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS:-}" "$#" "$@"
SH
  chmod +x "$fixture/bin/$agent"
done
export PATH="$fixture/bin:$PATH" HERDR_ENV=1
unset ANTHROPIC_BASE_URL OPENAI_BASE_URL CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS
curl() { return "$proxy_rc"; }
headroom() { :; }
proxy_rc=0
arg='two words; $HOME'
[[ "$(CLAUDE_TEAMS=1 claude "$arg")" == "http://127.0.0.1:9876"$'\n\n1\n1\n'"$arg" ]] || fail 'Claude route, teams or argv'
[[ "$(codex "$arg")" == $'\nhttp://127.0.0.1:9876/v1\n\n1\n'"$arg" ]] || fail 'Codex route or argv'
proxy_rc=1
if claude "$arg" 2>/dev/null || codex "$arg" 2>/dev/null; then fail 'proxy failure allowed launch'; fi
[[ "$(agy "$arg")" == $'\n\n\n1\n'"$arg" ]] || fail 'Antigravity launch'
[[ "$(HEADROOM_OFF=1 codex "$arg")" == $'\n\n\n1\n'"$arg" ]] || fail 'direct override'
print 'PASS: tmux picker, worktree grouping, agent resume, Herdr routing and bypasses'
