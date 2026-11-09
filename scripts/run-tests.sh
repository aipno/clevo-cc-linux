#!/usr/bin/env bash
#
# run-tests.sh - run the full offline test suite exactly as CI does.
#
# Usage:
#   scripts/run-tests.sh            # everything that can run without hardware
#   scripts/run-tests.sh --rust     # Rust workspace only
#   scripts/run-tests.sh --ui       # Qt UI only
#   scripts/run-tests.sh --kernel   # build the kernel module only
#
# Nothing here touches the hardware: the Rust and UI suites run against
# hand-written fixtures, and the kernel step only compiles the module.
#
# Requirements: cargo, rustfmt, clippy, cmake + Qt 6 dev packages (UI), a
# session bus for the D-Bus integration tests (dbus-run-session), kernel headers
# (kernel step).

set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

WANT_RUST=0
WANT_UI=0
WANT_KERNEL=0
if [ $# -eq 0 ]; then
    WANT_RUST=1; WANT_UI=1; WANT_KERNEL=1
else
    for arg in "$@"; do
        case "$arg" in
            --rust)   WANT_RUST=1 ;;
            --ui)     WANT_UI=1 ;;
            --kernel) WANT_KERNEL=1 ;;
            -h|--help) sed -n '2,20p' "$0"; exit 0 ;;
            *) echo "unknown option: $arg" >&2; exit 2 ;;
        esac
    done
fi

FAILED=0
step() {
    echo
    echo "=============================================================="
    echo "== $*"
    echo "=============================================================="
}
# Run a command, remember failure, keep going so one run shows every problem.
try() {
    if "$@"; then
        echo "-- OK: $*"
    else
        echo "!! FAILED: $*" >&2
        FAILED=1
    fi
}

# D-Bus integration tests are skipped (with a message) when no session bus is
# available; `dbus-run-session` provides a private one, matching CI.
bust() {
    if command -v dbus-run-session >/dev/null 2>&1; then
        dbus-run-session -- "$@"
    else
        echo "note: dbus-run-session not found; D-Bus tests will self-skip"
        "$@"
    fi
}

if [ "$WANT_RUST" = 1 ]; then
    step "Rust: formatting"
    try cargo fmt --all -- --check

    step "Rust: clippy (deny warnings)"
    try cargo clippy --workspace --all-targets --all-features -- -D warnings

    step "Rust: workspace tests"
    try bust cargo test --workspace

    step "Kernel protocol helpers: offline regression tests"
    try bash scripts/tests-kernel-gcmd.sh
    try bash scripts/tests-kernel-profile.sh
    try bash scripts/tests-kernel-charge.sh
fi

if [ "$WANT_UI" = 1 ]; then
    if ! command -v cmake >/dev/null 2>&1; then
        echo "!! skipping UI: cmake not found" >&2
        FAILED=1
    elif ! pkg-config --exists Qt6Core Qt6Quick Qt6DBus Qt6QuickControls2 2>/dev/null; then
        echo "!! skipping UI: Qt 6 development packages not installed" >&2
        FAILED=1
    else
        step "UI: configure"
        try cmake -S ui-qt -B build/ui-tests -DCMAKE_BUILD_TYPE=Release

        step "UI: build"
        try cmake --build build/ui-tests -j "$(nproc)"

        step "UI: Qt logic tests"
        try ctest --test-dir build/ui-tests --output-on-failure
    fi
fi

# Offline (needs no root and touches no files): the installer must restart a
# daemon that is already running, or an upgrade keeps serving the old binary.
step "Packaging: install.sh activation logic"
try scripts/tests-install-restart.sh

step "Packaging: passwordless polkit rule"
try bash scripts/tests-polkit-rule.sh

# An upgrade that leaves the old kernel module loaded keeps the old sysfs shape
# (fan_curve stays read-only). The installer must reload a stale module.
step "Packaging: install.sh driver-reload logic"
try scripts/tests-install-driver-reload.sh

if [ "$WANT_KERNEL" = 1 ]; then
    step "Kernel: GCMD argument ABI regression test"
    try scripts/tests-kernel-gcmd.sh

    step "Kernel: platform-profile mapping and write validation"
    try bash scripts/tests-kernel-profile.sh

    step "Kernel: FlexiCharger payloads, validation and recovery"
    try bash scripts/tests-kernel-charge.sh

    step "Kernel: build the clevo-cc module (from clean)"
    if [ -d "/lib/modules/$(uname -r)/build" ]; then
        # Build in a *copy*, from clean. Building in place reuses stale .o files
        # and hides syntax errors: a broken source tree built 'successfully'
        # because the object was left over from before the breakage, while DKMS
        # (which builds fresh in /usr/src) failed. Copying also keeps the tree
        # free of intermediate files.
        if try bash -c '
            set -e
            tmp="$(mktemp -d)"
            trap "rm -rf \"$tmp\"" EXIT
            cp kernel/clevo-cc/clevo-cc.c kernel/clevo-cc/Makefile "$tmp/"
            cd "$tmp"
            make KERNELRELEASE="$(uname -r)" >/dev/null
            test -f clevo-cc.ko
        '; then
            echo "   (clean build produced clevo-cc.ko)"
        fi
    else
        echo "!! skipping kernel: no headers for $(uname -r)" >&2
        echo "   install them (linux-headers / kernel-devel) to build the module"
    fi
fi

echo
echo "=============================================================="
if [ "$FAILED" = 0 ]; then
    echo "== ALL SELECTED CHECKS PASSED"
else
    echo "== SOME CHECKS FAILED (see !! above)"
fi
echo "=============================================================="
exit "$FAILED"
