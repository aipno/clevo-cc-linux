#!/usr/bin/env bash
# SPDX-License-Identifier: MIT OR Apache-2.0
#
# Migrate a source install to the locally built Arch package.
#
# The source installer writes files that pacman does not own, so installing the
# package on top would be refused as a file conflict. This script:
#   1. backs up the current config, binaries and integration files,
#   2. runs packaging/uninstall.sh (keeps /etc/clevo-cc and groups),
#   3. installs the .pkg.tar.zst and enables clevod,
#   4. verifies the daemon and prints rollback instructions.
#
# Usage:
#   sudo packaging/arch/migrate-source-to-package.sh \
#     /path/to/clevo-cc-linux-0.2.2-1-x86_64.pkg.tar.zst
#
# The source tree is never modified and the config is preserved.

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
readonly SCRIPT_DIR
REPO_ROOT="$(cd -- "${SCRIPT_DIR}/../.." && pwd)"
readonly REPO_ROOT

PKG="${1:-}"
[[ -n "$PKG" ]] || {
    echo "usage: sudo $0 /path/to/clevo-cc-linux-*.pkg.tar.zst" >&2
    exit 2
}
[[ -f "$PKG" ]] || {
    echo "package not found: $PKG" >&2
    exit 2
}
[[ $EUID -eq 0 ]] || {
    echo "must run as root (sudo $0 ...)" >&2
    exit 1
}
command -v pacman >/dev/null 2>&1 || {
    echo "pacman not found" >&2
    exit 1
}

BACKUP="/var/backups/clevo-cc-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$BACKUP"

log()  { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33mwarning:\033[0m %s\n' "$*" >&2; }

on_error() {
    warn "migration stopped before completion"
    warn "rollback: pacman -R clevo-cc-linux 2>/dev/null || true; ${REPO_ROOT}/packaging/install.sh --enable"
    warn "config and file backup: ${BACKUP}"
}
trap on_error ERR

log "backing up the current install to ${BACKUP}"
for path in \
    /etc/clevo-cc \
    /usr/bin/clevod \
    /usr/bin/clevo-cc \
    /usr/lib/systemd/system/clevod.service \
    /usr/share/dbus-1/system.d/org.clevo.CC.conf \
    /usr/share/polkit-1/actions/org.clevo.CC.policy \
    /usr/share/polkit-1/rules.d/49-clevo-cc.rules \
    /usr/lib/udev/rules.d/99-clevo-cc.rules \
    /usr/src/clevo-cc-0.2.2
do
    [[ -e "$path" ]] && cp -a --parents "$path" "$BACKUP"
done

# Only remove the source install when the current files are not pacman-owned.
if [[ -e /usr/bin/clevod ]] && ! pacman -Qo /usr/bin/clevod >/dev/null 2>&1; then
    log "removing the source install (config and groups are kept)"
    "${REPO_ROOT}/packaging/uninstall.sh"
else
    log "no unowned source install detected; installing over pacman files"
fi

log "installing ${PKG}"
pacman -U --noconfirm "$PKG"

if ! modprobe clevo-cc 2>/dev/null; then
    warn "clevo-cc module did not load; check 'dkms status' or reboot"
fi

log "enabling and starting clevod"
systemctl enable --now clevod.service

for _ in $(seq 1 20); do
    systemctl is-active --quiet clevod.service && break
    sleep 1
done

if ! systemctl is-active --quiet clevod.service; then
    journalctl -u clevod.service -n 40 --no-pager || true
    warn "clevod did not become active"
    warn "rollback: pacman -R clevo-cc-linux 2>/dev/null || true; ${REPO_ROOT}/packaging/install.sh --enable"
    warn "config backup: ${BACKUP}"
    exit 1
fi

log "daemon is active"
dkms status || true
pacman -Qo /usr/bin/clevod /usr/bin/clevo-cc /usr/share/clevo-cc/ui-pyside/main.py

cat <<EOF

Installed. Verify with:
  clevo-cc --transport dbus fan status
  clevo-cc-ui

Rollback (keeps /etc/clevo-cc):
  sudo pacman -R clevo-cc-linux 2>/dev/null || true
  sudo ${REPO_ROOT}/packaging/install.sh --enable

Config and file backup:
  ${BACKUP}
EOF
