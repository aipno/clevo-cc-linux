#!/usr/bin/env bash
# SPDX-License-Identifier: MIT OR Apache-2.0
#
# Build an Arch package from the current working tree (uncommitted changes
# included). The package is written to a temporary build directory and its path
# is printed; makepkg must run as the normal user, not root.
#
# Usage:
#   packaging/arch/build-local-package.sh [BUILD_DIR]
#
# Then install it with:
#   sudo packaging/arch/migrate-source-to-package.sh <printed package path>

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
readonly SCRIPT_DIR
REPO_ROOT="$(cd -- "${SCRIPT_DIR}/../.." && pwd)"
readonly REPO_ROOT
VERSION="$(sed -n 's/^version = "\(.*\)"/\1/p' "${REPO_ROOT}/Cargo.toml" | head -n1)"
readonly VERSION
readonly PKGREL="$(sed -n 's/^pkgrel=\(.*\)/\1/p' "${SCRIPT_DIR}/PKGBUILD" | head -n1)"
readonly SOURCE_NAME="clevo-cc-linux-${VERSION}"

[[ $EUID -ne 0 ]] || {
    echo "run as the normal user; makepkg refuses root" >&2
    exit 1
}
command -v makepkg >/dev/null 2>&1 || {
    echo "makepkg not found" >&2
    exit 1
}

BUILD="${1:-$(mktemp -d /tmp/clevo-cc-arch.XXXXXX)}"
mkdir -p "${BUILD}/stage/${SOURCE_NAME}"

rsync -a \
    --exclude='.git' \
    --exclude='target' \
    --exclude='build' \
    --exclude='__pycache__' \
    --exclude='.venv' \
    "${REPO_ROOT}/" "${BUILD}/stage/${SOURCE_NAME}/"

tar -C "${BUILD}/stage" -czf "${BUILD}/${SOURCE_NAME}.tar.gz" "${SOURCE_NAME}"
cp "${SCRIPT_DIR}/PKGBUILD" "${SCRIPT_DIR}/clevo-cc-linux.install" "$BUILD/"

(
    cd "$BUILD"
    makepkg -f
)

PACKAGE="${BUILD}/clevo-cc-linux-${VERSION}-${PKGREL}-x86_64.pkg.tar.zst"
[[ -f "$PACKAGE" ]] || {
    echo "package not found: $PACKAGE" >&2
    exit 1
}
echo
echo "package: $PACKAGE"
echo "install: sudo pacman -U '$PACKAGE'"
