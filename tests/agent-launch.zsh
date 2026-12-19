#!/bin/zsh -f
# Run with zsh -f tests/agent-launch.zsh. Agents, tuios, zellij, curl and headroom are stubbed.
set -e
source "${0:A:h:h}/config/80-functions.zsh"
fixture=$(mktemp -d)
fixture=${fixture:A}
trap 'rm -rf -- "$fixture"' EXIT
export HEADROOM_PORT=9876
unset ZELLIJ ZELLIJ_SESSION_NAME TUIOS_ENV HEADROOM_OFF CLAUDE_TEAMS

fail() { print -ru2 -- "FAIL: $*"; exit 1; }
mkdir "$fixture/bin"
for tool in claude codex agy tuios zellij; do
  cat > "$fixture/bin/$tool" <<'SH'
#!/bin/sh
printf '%s\n' "${ANTHROPIC_BASE_URL:-}" "${OPENAI_BASE_URL:-}" "${CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS:-}" "$#" "$@"
SH
  chmod +x "$fixture/bin/$tool"
done
# tuios also logs each call's argv, one bracketed word per arg.
cat >> "$fixture/bin/tuios" <<'SH'
for a in "$@"; do printf '[%s]' "$a"; done >> "$TUIOS_LOG"; echo >> "$TUIOS_LOG"
SH
export TUIOS_LOG="$fixture/tuios.log"
: > "$TUIOS_LOG"
export PATH="$fixture/bin:$PATH"
unset ANTHROPIC_BASE_URL OPENAI_BASE_URL CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS
curl() { return "$proxy_rc"; }
headroom() { :; }
proxy_rc=0
arg='two words; $HOME'

# Agents: Headroom route and argv intact, launched in place (zellij or not).
[[ "$(CLAUDE_TEAMS=1 claude "$arg")" == "http://127.0.0.1:9876"$'\n\n1\n1\n'"$arg" ]] || fail 'Claude route, teams or argv'
[[ "$(ZELLIJ=0 codex "$arg")" == $'\nhttp://127.0.0.1:9876/v1\n\n1\n'"$arg" ]] || fail 'Codex route or argv'
[[ "$(HEADROOM_OFF=1 codex "$arg")" == $'\n\n\n1\n'"$arg" ]] || fail 'direct override'
proxy_rc=1
if claude "$arg" 2>/dev/null || codex "$arg" 2>/dev/null; then fail 'proxy failure allowed launch'; fi

# Siblings: tuios UI refused inside zellij, zellij/zj refused inside tuios; control commands pass.
export ZELLIJ=0 ZELLIJ_SESSION_NAME=main
for argv in '' new attach; do
  if tuios ${=argv} 2>/dev/null; then fail "tuios '$argv' opened inside zellij"; fi
done
[[ "$(tuios ls)" == $'\n\n\n1\nls' ]] || fail 'tuios ls blocked inside zellij'
unset ZELLIJ ZELLIJ_SESSION_NAME
[[ "$(tuios)" == $'\n\n\n0' ]] || fail 'tuios blocked outside zellij'
if TUIOS_ENV=1 zj 2>/dev/null; then fail 'zj opened inside tuios'; fi
export TUIOS_ENV=1
for argv in '' 'attach x' 'a x' 'watch x' options terminal '-s x' '-l compact'; do
  if zellij ${=argv} 2>/dev/null; then fail "zellij '$argv' opened inside tuios"; fi
done
[[ "$(zellij ls)" == $'\n\n\n1\nls' ]] || fail 'zellij ls blocked inside tuios'
[[ "$(zellij --version)" == $'\n\n\n1\n--version' ]] || fail 'zellij --version blocked inside tuios'
unset TUIOS_ENV
[[ "$(zellij -s x)" == $'\n\n\n2\n-s\nx' ]] || fail 'zellij blocked outside tuios'
[[ "$(zj)" == $'\n\n\n3\nattach\n--create\nmain' ]] || fail 'zj default session'
[[ "$(zj work)" == *$'\nwork' ]] || fail 'zj named session'

# Agents open in tuios from a plain terminal (TTY faked): session from the dir name,
# new --detach, new-window with the routed argv intact, then attach.
_agent_tty() { return 0; }
proxy_rc=0
repo="$fixture/my repo!"
mkdir "$repo"
cd "$repo"
: > "$TUIOS_LOG"
claude "$arg" >/dev/null
expected="[new][my-repo-][--detach]
[new-window][-s][my-repo-][--cwd][$repo][claude][--][env][ANTHROPIC_BASE_URL=http://127.0.0.1:9876][$fixture/bin/claude][$arg]
[attach][my-repo-]"
[[ "$(<$TUIOS_LOG)" == "$expected" ]] || fail "claude tuios launch: $(<$TUIOS_LOG)"
: > "$TUIOS_LOG"
agy --continue >/dev/null
[[ "$(<$TUIOS_LOG)" == *"[new-window][-s][my-repo-][--cwd][$repo][agy][--][$fixture/bin/agy][--continue]"* ]] || fail 'agy tuios launch'
: > "$TUIOS_LOG"
HEADROOM_OFF=1 codex >/dev/null
[[ "$(<$TUIOS_LOG)" == *"[codex][--][env][$fixture/bin/codex]"* ]] || fail 'HEADROOM_OFF codex should still open in tuios'

# In place (no tuios call): inside tuios, inside zellij, non-interactive flags, subcommands, help.
: > "$TUIOS_LOG"
[[ "$(TUIOS_ENV=1 claude "$arg")" == "http://127.0.0.1:9876"$'\n\n\n1\n'"$arg" ]] || fail 'claude in tuios not in place'
[[ "$(ZELLIJ=0 claude "$arg")" == "http://127.0.0.1:9876"$'\n\n\n1\n'"$arg" ]] || fail 'claude in zellij not in place'
claude -p "$arg" >/dev/null
claude --model opus --print "$arg" >/dev/null
claude mcp list >/dev/null
codex exec "$arg" >/dev/null
agy -p hi >/dev/null
agy --help >/dev/null
[[ ! -s "$TUIOS_LOG" ]] || fail "in-place call reached tuios: $(<$TUIOS_LOG)"
cd /

print 'PASS: Headroom routing, bypasses, tuios/zellij sibling guards, agent tuios launch'
