#!/bin/bash
# Cloud setup script for y-miyazaki/config (ported from env/common/Dockerfile and .devcontainer)
# Policy: keep this roughly identical to the Dev Container (env/common/Dockerfile, mise.toml, .devcontainer).
# When those change, update this file and the claude.ai environment settings too.
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

# apt packages from the Dockerfile (install only the missing ones)
pkgs=()
for p in make openssl git tar curl zip jq groff gcc bison python3 python3-dev python3-pip fish; do
    dpkg -s "$p" > /dev/null 2>&1 || pkgs+=("$p")
done
if [ "${#pkgs[@]}" -gt 0 ]; then
    apt-get update || true
    apt-get install -y --no-install-recommends "${pkgs[@]}"
fi

# AWS Session Manager plugin (same unpinned "latest" URL as the Dockerfile)
if ! command -v session-manager-plugin > /dev/null 2>&1; then
    deb="$(mktemp --suffix=.deb)"
    curl -fsSL "https://s3.amazonaws.com/session-manager-downloads/plugin/latest/ubuntu_64bit/session-manager-plugin.deb" -o "$deb"
    dpkg -i "$deb"
    rm -f "$deb"
fi

# mise, pinned to the version in env/common/Dockerfile and checked against SHASUMS256.txt
# Renovate (renovate/github-actions-tool-version.json) updates this in the same group as the Dockerfile
MISE_VERSION=v2026.12.19
A="mise-${MISE_VERSION}-linux-x64"
U="https://github.com/jdx/mise/releases/download/${MISE_VERSION}"
tmp="$(mktemp -d)"
(
    cd "$tmp"
    curl -fsSLO "${U}/${A}"
    curl -fsSLO "${U}/SHASUMS256.txt"
    grep " \./${A}\$" SHASUMS256.txt | sha256sum -c -
    install -m 0755 "$A" /usr/local/bin/mise
)
rm -rf "$tmp"

# Put mise shims on PATH (login shells and .bashrc; prepend so it works before the interactive guard)
# shellcheck disable=SC2016 # $HOME is expanded by the shell that reads the written line
line='export PATH="$HOME/.local/share/mise/shims:$PATH"'
echo "$line" > /etc/profile.d/mise.sh
grep -qF "$line" "$HOME/.bashrc" 2> /dev/null || sed -i "1i $line" "$HOME/.bashrc"

# Trust every mise.toml under /home/user, including repositories cloned after this script runs
mise settings add trusted_config_paths /home/user

# Tools from mise.toml: runtimes now, lazy tools on first use
if [ -f config/mise.toml ]; then
    cd config
    NPM_CONFIG_IGNORE_SCRIPTS=true mise install --yes python node pnpm aqua
    NPM_CONFIG_IGNORE_SCRIPTS=true mise install --yes
    mise reshim

    # Expose mise tools to shells without the shims on PATH. ~/.local/bin comes before the
    # image's own tools, so the mise.toml version wins; outside a mise project a shim falls
    # back to the next command on PATH. Real files already in ~/.local/bin are kept.
    mkdir -p "$HOME/.local/bin"
    for s in "$HOME"/.local/share/mise/shims/*; do
        [ -e "$s" ] || continue # no shims: the glob stays as it is
        n="${s##*/}"
        link="$HOME/.local/bin/$n"
        if [ -e "$link" ] && [ ! -L "$link" ]; then
            continue
        fi
        ln -sfn "$s" "$link"
    done

    # Run the prek hooks on every commit. Repositories are cloned fresh per session, so
    # .git/hooks would be lost: use a system-wide hooks path, which the environment cache
    # keeps. Repositories without .pre-commit-config.yaml are skipped by the hook.
    prek util init-template-dir -t pre-commit /usr/local/share/prek-git
    git config --system core.hooksPath /usr/local/share/prek-git/hooks
fi
