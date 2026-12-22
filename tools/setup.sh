#!/bin/sh
# Installs the pinned toolchain into .tools/ inside this repo (no root) and enables the git hooks.
# Safe to re-run: finished parts are skipped. Remove everything with `make distclean`.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
tools=$root/.tools

OSS_DATE=2026-12-22
OSS_SHA=6a023ae68253755925c649da558f60a2ec11c975f95d70f2430b51f2aae6cf07
ELAN_VERSION=4.5.0
ELAN_SHA=797beeb1244d07a6887942f85b32b5c03339c5a69adbb24ffa6ca747eb6bd5e4
GITLEAKS_VERSION=8.30.1
GITLEAKS_SHA=551f6fc83ea457d62a0d98237cbad105af8d557003051f41f3e7ca7b3f2470eb

[ "$(uname -sm)" = "Linux x86_64" ] || { echo "only Linux x86_64 is supported"; exit 1; }
for cmd in curl tar sha256sum git uv; do
    command -v "$cmd" >/dev/null || { echo "missing prerequisite: $cmd"; exit 1; }
done

mkdir -p "$tools/bin"
tmp=$(mktemp -d "$tools/tmp.XXXXXX"); trap 'rm -rf "$tmp"' EXIT

fetch() { # url sha256 file
    curl -fL --retry 3 -o "$tmp/$3" "$1"
    echo "$2  $tmp/$3" | sha256sum -c -
}

if [ ! -x "$tools/oss-cad-suite/bin/yosys" ]; then
    stamp=$(echo "$OSS_DATE" | tr -d -)
    fetch "https://github.com/YosysHQ/oss-cad-suite-build/releases/download/$OSS_DATE/oss-cad-suite-linux-x64-$stamp.tgz" "$OSS_SHA" oss.tgz
    tar -xzf "$tmp/oss.tgz" -C "$tmp"
    rm -rf "$tools/oss-cad-suite" "$tmp/oss.tgz"
    mv "$tmp/oss-cad-suite" "$tools/oss-cad-suite"
fi

export ELAN_HOME="$tools/elan"
if [ ! -x "$ELAN_HOME/bin/elan" ]; then
    fetch "https://github.com/leanprover/elan/releases/download/v$ELAN_VERSION/elan-x86_64-unknown-linux-gnu.tar.gz" "$ELAN_SHA" elan.tgz
    tar -xzf "$tmp/elan.tgz" -C "$tmp"
    "$tmp/elan-init" -y --no-modify-path --default-toolchain none
fi
for file in "$root"/projects/*/lean/lean-toolchain; do
    toolchain=$(cat "$file")
    "$ELAN_HOME/bin/elan" toolchain list | grep -qF "$toolchain" \
        || "$ELAN_HOME/bin/elan" toolchain install "$toolchain"
done

if [ ! -x "$tools/bin/gitleaks" ]; then
    fetch "https://github.com/gitleaks/gitleaks/releases/download/v$GITLEAKS_VERSION/gitleaks_${GITLEAKS_VERSION}_linux_x64.tar.gz" "$GITLEAKS_SHA" gitleaks.tgz
    tar -xzf "$tmp/gitleaks.tgz" -C "$tools/bin" gitleaks
fi

# Laptop-side Python (serial plots): interpreter and packages also stay in .tools/.
UV_CACHE_DIR="$tools/uv-cache" UV_PYTHON_INSTALL_DIR="$tools/python" \
UV_PROJECT_ENVIRONMENT="$tools/venv" UV_PYTHON_PREFERENCE=only-managed \
    uv sync --frozen --project "$root"

git -C "$root" config core.hooksPath .githooks
[ -f "$root/.githooks/denylist.local" ] || cp "$root/.githooks/denylist.example" "$root/.githooks/denylist.local"
echo "done. USB access needs one more step: sudo tools/install-udev.sh"
