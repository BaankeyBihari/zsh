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
for tool in claude codex tuios zellij; do
  cat > "$fixture/bin/$tool" <<'SH'
#!/bin/sh
printf '%s\n' "${ANTHROPIC_BASE_URL:-}" "${OPENAI_BASE_URL:-}" "${CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS:-}" "$#" "$@"
SH
  chmod +x "$fixture/bin/$tool"
done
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
print 'PASS: Headroom routing, bypasses, tuios/zellij sibling guards'
