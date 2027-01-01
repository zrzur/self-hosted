#!/usr/bin/env bash
# Tests of ./zrzur that need no Docker: who can sign up, and who can read the
# keys. Works on a copy in a temporary folder. File modes are checked on Linux.
# shellcheck disable=SC1091,SC2030,SC2031,SC2329
set -u
here=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/zrzur-test.XXXXXX") || exit 1
trap 'rm -rf "$work"' EXIT
failed=0
umask 022

check() { # what, expected, got
    if [ "$2" = "$3" ]; then echo "ok      $1"; else echo "FAILED  $1: expected \"$2\", got \"$3\""; failed=1; fi
}
modes() { [ "$(uname -s)" = Linux ]; }
fresh() { rm -rf "$work/server"; mkdir -p "$work/server"; cp "$here"/{zrzur,generate_config.sh,secrets.env.example} "$work/server/"; }
in_server() ( # run commands with the functions of ./zrzur, the outside world replaced
    cd "$work/server" || exit 1
    . ./zrzur
    docker() { return 0; }
    port_busy() { return 1; }
    port_owner() { :; }
    check_dns() { return 0; }
    lan_address() { echo 192.0.2.10; }
    ASSUME_YES=1
    [ -n "${NO_KEYS:-}" ] || export ZRZUR_TURNSTILE_SITEKEY=own-site ZRZUR_TURNSTILE_SECRET=own-secret
    interactive() { return 1; }
    "$@"
)
choice() { in_server signup_choice; }
warning() { in_server warn_open_signup | grep -c WARNING; }

fresh; in_server configure domain chat.example.com 0 "" >/dev/null
check "new, on the internet: closed" true "$(choice)"
check "  and no warning" 0 "$(warning)"
if modes; then
    check "  secrets.env is private" 600 "$(stat -c %a "$work/server/secrets.env")"
    check "  livekit.yml is private" 600 "$(stat -c %a "$work/server/livekit.yml")"
    check "  Revolt.toml can be read by the services" 644 "$(stat -c %a "$work/server/Revolt.toml")"
fi
in_server set_signup open; in_server configure domain talk.example.com 0 "" >/dev/null
check "opened by the operator, then a new address: stays open" false "$(choice)"
check "  with a warning" 1 "$(warning)"

# no captcha as long as people need a code
keys() { grep -c "^REVOLT__API__SECURITY__CAPTCHA__TURNSTILE_" "$work/server/secrets.env"; }
fresh; NO_KEYS=1 in_server configure domain chat.example.com 0 "" >/dev/null
check "no captcha keys: installed, closed" true "$(choice)"
check "  without keys" 0 "$(keys)"
NO_KEYS=1 in_server cmd_signup open >/dev/null 2>&1
check "  opening needs the keys" 1 "$?"
check "  and it stays closed without them" true "$(choice)"
in_server ask_captcha chat.example.com >/dev/null; in_server set_signup open
check "  with them it opens" "false 2" "$(choice) $(keys)"
fresh; echo ZRZUR_BACKEND_TAG=27.0.2 > "$work/server/.env"
NO_KEYS=1 in_server configure domain chat.example.com 0 "" >/dev/null 2>&1
check "an older server, pinned: the keys are asked for" 1 "$?"

for to in domain network; do
    name=chat.example.com; [ $to = network ] && name=home.test
    fresh; in_server configure local "" 0 "" >/dev/null
    check "this computer only: no choice made" "" "$(choice)"
    check "  and no warning" 0 "$(warning)"
    in_server configure $to $name 0 "" >/dev/null
    check "this computer, then $to: closed" true "$(choice)"
done
fresh; in_server configure local "" 0 "" >/dev/null; in_server set_signup open
in_server configure domain chat.example.com 1 "" >/dev/null
check "opened on this computer, then behind a proxy: closed" true "$(choice)"

# an installation made with generate_config.sh, from before ./zrzur
legacy() {
    fresh
    (cd "$work/server" && ZRZUR_BEHIND_PROXY=n ZRZUR_VIDEO=y bash ./generate_config.sh chat.example.com) >/dev/null 2>&1 < /dev/null
    sed -i.bak 's/^  udp_port: 7882$/  port_range_start: 50000\n  port_range_end: 50100/' "$work/server/livekit.yml"
    echo ZRZUR_BACKEND_TAG=27.0.0 >> "$work/server/.env"
}
legacy
in_server repair >/dev/null
check "old installation, repaired: not changed" "" "$(choice)"
check "  but warned" 1 "$(warning)"
in_server configure domain chat.example.com 0 "" >/dev/null
check "old installation without a choice, taken over: closed" true "$(choice)"
check "  keeps its voice ports" 50000-50100 "$(sed -n 's/^ZRZUR_VOICE_UDP_PORTS=//p' "$work/server/.env")"
check "  keeps its pinned version" 27.0.0 "$(sed -n 's/^ZRZUR_BACKEND_TAG=//p' "$work/server/.env")"
legacy; printf '\n[api.registration]\ninvite_only = false\n' >> "$work/server/Revolt.toml"
in_server configure domain chat.example.com 0 "" >/dev/null
check "old installation, opened in Revolt.toml: stays open" false "$(choice)"
check "  with a warning" 1 "$(warning)"

# rewriting secrets.env: private from the first byte, nothing left behind
cd "$work/server" || exit 1
before=$(cksum < secrets.env)
echo stale > secrets.env.new; chmod 644 secrets.env.new
mkfifo slow
in_server set_secrets SOME_KEY= < slow &
exec 9> slow
for _ in $(seq 50); do [ -s secrets.env.new ] && ! grep -q stale secrets.env.new && break; sleep 0.1; done
modes && check "the new copy is private while it is written" 600 "$(stat -c %a secrets.env.new 2>/dev/null)"
pkill -TERM -P $! 2>/dev/null; kill -TERM $! 2>/dev/null
exec 9>&-
wait 2>/dev/null
# the shell that was writing may outlive its parent for a moment
for _ in $(seq 50); do [ -e secrets.env.new ] || break; sleep 0.1; done
check "stopped half way: no copy is left" no "$([ -e secrets.env.new ] && echo yes || echo no)"
check "  and secrets.env is as before" "$before" "$(cksum < secrets.env)"
echo "SOME_KEY='1'" | in_server set_secrets SOME_KEY=
echo "SOME_KEY='2'" | in_server set_secrets SOME_KEY=
check "a key is replaced, not added twice" "SOME_KEY='2'" "$(grep '^SOME_KEY' secrets.env)"
modes && check "secrets.env is still private" 600 "$(stat -c %a secrets.env)"

[ "$failed" -eq 0 ] && echo "All of them passed."
exit "$failed"
