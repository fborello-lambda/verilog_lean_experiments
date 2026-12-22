# Shared by pre-commit and commit-msg. Reads text on stdin, reports leaks.
HOOK_DIR=$(cd "$(dirname "$0")" && pwd)

EMAIL_RE='[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}'
EMAIL_ALLOW='^(noreply@anthropic\.com|.*@users\.noreply\.github\.com|.*@example\.(com|org)|git@github\.com)$'
HOMEDIR_RE='(/home|/Users)/[A-Za-z0-9._-]+'
KEY_RE='BEGIN [A-Z ]*PRIVATE KEY'

scan_text() { # $1 = label
    text=$(cat)
    bad=0
    hits=$(printf '%s\n' "$text" | grep -oE "$EMAIL_RE" | grep -vE "$EMAIL_ALLOW")
    [ -n "$hits" ] && { echo "hook: email address in $1:"; echo "$hits" | sort -u; bad=1; }
    hits=$(printf '%s\n' "$text" | grep -oE "$HOMEDIR_RE")
    [ -n "$hits" ] && { echo "hook: local home path in $1:"; echo "$hits" | sort -u; bad=1; }
    printf '%s\n' "$text" | grep -qE "$KEY_RE" && { echo "hook: private key in $1"; bad=1; }
    if [ -f "$HOOK_DIR/denylist.local" ]; then
        while IFS= read -r term; do
            case $term in ''|\#*) continue ;; esac
            printf '%s\n' "$text" | grep -qiF -- "$term" && { echo "hook: denylisted term in $1: $term"; bad=1; }
        done < "$HOOK_DIR/denylist.local"
    fi
    return $bad
}
