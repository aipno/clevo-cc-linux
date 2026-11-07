#!/usr/bin/env bash
# SPDX-License-Identifier: MIT OR Apache-2.0
#
# Build distribution packages for clevo-cc-linux.
#
#   deb      clevo-cc-linux + clevo-cc-linux-dkms
#   rpm      clevo-cc-linux, %post drives dkms
#   all      deb + rpm
#
# The desktop UI (ui-pyside) is run from source and is not packaged here.
#
# Debian packages are assembled directly with dpkg-deb, so no debhelper / dh is
# needed (it is not available outside Debian). packaging/debian/ is kept for
# people building inside a real Debian environment.
#
# Usage:
#   packaging/build-packages.sh [deb] [rpm] [all]
#
# Requirements (by target):
#   deb       dpkg (dpkg-deb), cargo
#   rpm       rpm-tools (rpmbuild), cargo
#
# Output goes to dist/.

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
readonly SCRIPT_DIR
REPO_ROOT="$(cd -- "${SCRIPT_DIR}/.." && pwd)"
readonly REPO_ROOT
readonly DIST="${REPO_ROOT}/dist"
PKGVER="$(sed -n 's/^version = "\(.*\)"/\1/p' "${REPO_ROOT}/Cargo.toml" | head -n1)"
readonly PKGVER
readonly ARCH_DEB="amd64"

# Build scratch space lives next to the repo, not in /tmp (which is often a
# small tmpfs and can fill up with a full source-tree copy).
readonly WORK_ROOT="${REPO_ROOT}/dist/.work"
mkdir -p "$WORK_ROOT"
workdir() { mktemp -d "${WORK_ROOT}/XXXXXX"; }

log()  { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31merror:\033[0m %s\n' "$*" >&2; exit 1; }

build_rust() {
    log "building daemon + CLI (release)"
    ( cd "${REPO_ROOT}" && cargo build --release --locked -p clevod -p clevo-cc-cli )
}

# ---------------------------------------------------------------- deb --------
# Populate a package root with the shared files (daemon, CLI, integration).
deb_stage_main() {
    local root="$1"
    install -Dm755 "${REPO_ROOT}/target/release/clevod"   "$root/usr/bin/clevod"
    install -Dm755 "${REPO_ROOT}/target/release/clevo-cc" "$root/usr/bin/clevo-cc"
    install -Dm644 "${SCRIPT_DIR}/dbus/org.clevo.CC.conf"     "$root/usr/share/dbus-1/system.d/org.clevo.CC.conf"
    install -Dm644 "${SCRIPT_DIR}/polkit/org.clevo.CC.policy" "$root/usr/share/polkit-1/actions/org.clevo.CC.policy"
    install -Dm644 "${SCRIPT_DIR}/polkit/49-clevo-cc.rules"   "$root/usr/share/polkit-1/rules.d/49-clevo-cc.rules"
    install -Dm644 "${SCRIPT_DIR}/systemd/clevod.service"     "$root/lib/systemd/system/clevod.service"
    install -Dm644 "${SCRIPT_DIR}/udev/99-clevo-cc.rules"     "$root/lib/udev/rules.d/99-clevo-cc.rules"
    install -Dm644 "${SCRIPT_DIR}/man/clevod.8"   "$root/usr/share/man/man8/clevod.8"
    install -Dm644 "${SCRIPT_DIR}/man/clevo-cc.1" "$root/usr/share/man/man1/clevo-cc.1"
    install -Dm644 "${REPO_ROOT}/LICENSES/MIT.txt"          "$root/usr/share/doc/clevo-cc-linux/copyright.MIT.txt"
    install -Dm644 "${REPO_ROOT}/LICENSES/Apache-2.0.txt"   "$root/usr/share/doc/clevo-cc-linux/copyright.Apache-2.0.txt"
    install -Dm644 "${REPO_ROOT}/LICENSES/GPL-2.0.txt"      "$root/usr/share/doc/clevo-cc-linux/copyright.GPL-2.0.txt"
}

# Write a DEBIAN/control file.
deb_control() {
    local root="$1" name="$2" deps="$3" desc="$4"
    local size
    size="$(du -sk "$root" | cut -f1)"
    install -d "$root/DEBIAN"
    cat > "$root/DEBIAN/control" <<EOF
Package: ${name}
Version: ${PKGVER}-1
Architecture: ${ARCH_DEB}
Maintainer: aipno <aipno@iswxl.cn>
Installed-Size: ${size}
Depends: ${deps}
Section: utils
Priority: optional
Homepage: https://github.com/aipno/clevo-cc-linux
Description: ${desc}
EOF
}

build_deb() {
    command -v dpkg-deb >/dev/null || die "dpkg-deb not found (install dpkg)"
    build_rust

    log "building .deb"
    local work
    work="$(workdir)"
    mkdir -p "${DIST}"

    # --- clevo-cc-linux -------------------------------------------------------
    local main="${work}/main"
    deb_stage_main "$main"
    deb_control "$main" "clevo-cc-linux" \
        "dbus, polkitd | policykit-1, clevo-cc-linux-dkms" \
        "Clevo control center (fan and performance mode)"
    # Enable the daemon and reload udev on install/removal.
    cat > "$main/DEBIAN/postinst" <<'EOF'
#!/bin/sh
set -e
if [ "$1" = "configure" ]; then
    getent group clevo-cc >/dev/null 2>&1 || groupadd -r clevo-cc
    getent group clevo-cc-control >/dev/null 2>&1 || groupadd -r clevo-cc-control
    systemctl daemon-reload >/dev/null 2>&1 || true
    /usr/bin/udevadm control --reload-rules >/dev/null 2>&1 || true
    /usr/bin/udevadm trigger --subsystem-match=platform >/dev/null 2>&1 || true
fi
exit 0
EOF
    cat > "$main/DEBIAN/prerm" <<'EOF'
#!/bin/sh
set -e
if [ "$1" = "remove" ] || [ "$1" = "purge" ]; then
    systemctl disable --now clevod.service >/dev/null 2>&1 || true
fi
exit 0
EOF
    chmod 0755 "$main/DEBIAN/postinst" "$main/DEBIAN/prerm"
    dpkg-deb --build --root-owner-group "$main" \
        "${DIST}/clevo-cc-linux_${PKGVER}-1_${ARCH_DEB}.deb"

    # --- clevo-cc-linux-dkms --------------------------------------------------
    local dkms="${work}/dkms"
    install -d "$dkms/usr/src/clevo-cc-${PKGVER}"
    cp -a "${REPO_ROOT}/kernel/clevo-cc/." "$dkms/usr/src/clevo-cc-${PKGVER}/"
    rm -f "$dkms/usr/src/clevo-cc-${PKGVER}/"*.ko \
          "$dkms/usr/src/clevo-cc-${PKGVER}/"*.o \
          "$dkms/usr/src/clevo-cc-${PKGVER}/"*.mod* \
          "$dkms/usr/src/clevo-cc-${PKGVER}/Module.symvers" \
          "$dkms/usr/src/clevo-cc-${PKGVER}/modules.order"
    sed -i "s/@VERSION@/${PKGVER}/g" "$dkms/usr/src/clevo-cc-${PKGVER}/dkms.conf"
    deb_control "$dkms" "clevo-cc-linux-dkms" "dkms" \
        "clevo-cc ACPI platform driver (DKMS)"
    cat > "$dkms/DEBIAN/postinst" <<EOF
#!/bin/sh
set -e
if [ "\$1" = "configure" ] && command -v dkms >/dev/null 2>&1; then
    dkms add -m clevo-cc -v ${PKGVER} >/dev/null 2>&1 || true
    if [ -d "/lib/modules/\$(uname -r)/build" ]; then
        dkms build -m clevo-cc -v ${PKGVER} >/dev/null 2>&1 || true
        dkms install -m clevo-cc -v ${PKGVER} >/dev/null 2>&1 || true
        modprobe clevo-cc >/dev/null 2>&1 || true
    fi
fi
exit 0
EOF
    cat > "$dkms/DEBIAN/prerm" <<EOF
#!/bin/sh
set -e
if [ "\$1" = "remove" ] || [ "\$1" = "purge" ]; then
    modprobe -r clevo-cc >/dev/null 2>&1 || true
    command -v dkms >/dev/null 2>&1 && \
        dkms remove -m clevo-cc -v ${PKGVER} --all >/dev/null 2>&1 || true
fi
exit 0
EOF
    chmod 0755 "$dkms/DEBIAN/postinst" "$dkms/DEBIAN/prerm"
    dpkg-deb --build --root-owner-group "$dkms" \
        "${DIST}/clevo-cc-linux-dkms_${PKGVER}-1_${ARCH_DEB}.deb"

    rm -rf "$work"
    log "wrote $(find "${DIST}" -maxdepth 1 -name '*.deb' | wc -l) .deb to dist/"
}

# ---------------------------------------------------------------- rpm --------
build_rpm() {
    command -v rpmbuild >/dev/null || die "rpmbuild not found (install rpm-tools)"
    build_rust

    log "building .rpm"
    local top
    top="$(workdir)"
    mkdir -p "$top"/{BUILD,RPMS,SOURCES,SPECS,SRPMS}

    local stage="$top/stage/clevo-cc-linux-${PKGVER}"
    mkdir -p "$stage"
    # Prefer the tracked tree (small, no target/); fall back to a filtered copy.
    if ( cd "${REPO_ROOT}" && git rev-parse --is-inside-work-tree >/dev/null 2>&1 ); then
        ( cd "${REPO_ROOT}" && git archive --format=tar HEAD ) | tar -x -C "$stage"
    else
        ( cd "${REPO_ROOT}" && tar -cf - \
            --exclude=./target --exclude=./dist --exclude=./.git . ) | tar -x -C "$stage"
    fi

    tar -czf "$top/SOURCES/clevo-cc-linux-${PKGVER}.tar.gz" -C "$top/stage" "clevo-cc-linux-${PKGVER}"
    cp "${SCRIPT_DIR}/rpm/clevo-cc-linux.spec" "$top/SPECS/"

    # --nodeps skips BuildRequires resolution: this may run on a non-RPM host
    # (e.g. Ubuntu CI) where cargo/rust are installed via apt, not as rpm
    # packages. The toolchain is already present, which is what matters.
    rpmbuild --nodeps \
        --define "_topdir $top" --define "version ${PKGVER}" \
        -bb "$top/SPECS/clevo-cc-linux.spec"
    mkdir -p "${DIST}"
    find "$top/RPMS" -name '*.rpm' -exec cp {} "${DIST}/" \;
    rm -rf "$top"
    log "wrote $(find "${DIST}" -maxdepth 1 -name '*.rpm' | wc -l) .rpm to dist/"
}

main() {
    [[ $# -eq 0 ]] && set -- all
    for target in "$@"; do
        case "$target" in
            deb)      build_deb ;;
            rpm)      build_rpm ;;
            all)      build_deb; build_rpm ;;
            *)        die "unknown target: $target (deb|rpm|all)" ;;
        esac
    done
    log "done. artifacts in ${DIST}/"
}

main "$@"
