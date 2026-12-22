#!/bin/sh
# Installs the toolchain into the home directory (no root) and enables the git hooks.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
OSS_DATE=2026-12-22
GITLEAKS_VERSION=8.30.1
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT

if [ ! -x "$HOME/tools/oss-cad-suite/bin/yosys" ]; then
    stamp=$(echo "$OSS_DATE" | tr -d -)
    curl -fL -o "$tmp/oss.tgz" "https://github.com/YosysHQ/oss-cad-suite-build/releases/download/$OSS_DATE/oss-cad-suite-linux-x64-$stamp.tgz"
    mkdir -p "$HOME/tools" && tar -xzf "$tmp/oss.tgz" -C "$HOME/tools"
fi

if [ ! -x "$HOME/.elan/bin/elan" ]; then
    curl -fsSL -o "$tmp/elan-init.sh" https://raw.githubusercontent.com/leanprover/elan/master/elan-init.sh
    sh "$tmp/elan-init.sh" -y --default-toolchain none
fi

if [ ! -x "$HOME/.local/bin/gitleaks" ]; then
    base=https://github.com/gitleaks/gitleaks/releases/download/v$GITLEAKS_VERSION
    file=gitleaks_${GITLEAKS_VERSION}_linux_x64.tar.gz
    curl -fsSL -o "$tmp/$file" "$base/$file"
    curl -fsSL -o "$tmp/sums" "$base/gitleaks_${GITLEAKS_VERSION}_checksums.txt"
    (cd "$tmp" && sha256sum --ignore-missing -c sums && tar -xzf "$file" gitleaks)
    mkdir -p "$HOME/.local/bin" && install -m755 "$tmp/gitleaks" "$HOME/.local/bin/"
fi

# Laptop-side Python (serial plots).
uv venv --allow-existing "$root/.venv"
uv pip install --python "$root/.venv/bin/python" -r "$root/requirements.txt"

git -C "$root" config core.hooksPath .githooks
[ -f "$root/.githooks/denylist.local" ] || cp "$root/.githooks/denylist.example" "$root/.githooks/denylist.local"
echo "done. USB access needs one more step: sudo tools/install-udev.sh"
