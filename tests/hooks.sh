#!/bin/sh
# Runs the git hooks against throwaway repos. Fixtures are assembled at run time
# so this file does not trip the scanner itself.
set -u
root=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
pass=0; fail=0
at='@'
# The throwaway repos have no .tools/, so point the hook at ours.
export GITLEAKS="$root/.tools/bin/gitleaks"

try() { # expected(ok|block) name file content message
    rm -rf "$tmp/r"; git init -q "$tmp/r"
    cp -r "$root/.githooks" "$tmp/r/.githooks"; rm -f "$tmp/r/.githooks/denylist.local"
    echo 'zz-secret-term' > "$tmp/r/.githooks/denylist.local"
    ( cd "$tmp/r" && git config core.hooksPath .githooks \
        && git config user.name t && git config user.email "t${at}example.com" \
        && printf '%s\n' "$4" > "$3" && git add -f "$3" && git commit -qm "$5" ) >/dev/null 2>&1
    [ $? -eq 0 ] && got=ok || got=block
    if [ "$got" = "$1" ]; then pass=$((pass+1)); else fail=$((fail+1)); echo "FAIL: $2 (got $got)"; fi
}

try ok    "clean commit"      a.txt "hello"                      "feat: add a"
try block "bad message"       a.txt "hello"                      "added stuff"
try block "email"             a.txt "me: someone${at}gmail.com"  "feat: add a"
try block "email in message"  a.txt "hello"                      "feat: ping someone${at}gmail.com"
try block "home path"         a.txt "see /ho""me/alice/x"        "feat: add a"
try block "private key"       a.txt "-----BEGIN RSA PRIVATE"" KEY-----" "feat: add a"
try block "env file"          .env  "X=1"                        "feat: add env"
try block "denylisted term"   a.txt "ZZ-Secret-Term"             "feat: add a"
try block "github token"      a.txt "token = ghp_""$(printf 'aB3dE5fG7hJ9kL1mN2pQ4rS6tU8vW0xY2zA4')" "feat: add a"

echo "hooks: $pass passed, $fail failed"
[ $fail -eq 0 ]
