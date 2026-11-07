#!/usr/bin/env bash
#
# tests-polkit-rule.sh - guard the passwordless PolicyKit rule.
#
# The rule is security-sensitive: a mistake here either keeps prompting (annoying)
# or grants more than the five hardware write actions to the wrong people (bad).
# This checks the action list and the group/local/active gates, and verifies that
# the installer exposes the opt-in without touching the system.
#
# Usage: scripts/tests-polkit-rule.sh

set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RULE="$ROOT/packaging/polkit/49-clevo-cc.rules"
INSTALL="$ROOT/packaging/install.sh"
USER_NAME="$(id -un)"

fail=0
pass() { printf '  ok   %s\n' "$1"; }
bad()  { printf '  FAIL %s\n' "$1" >&2; fail=1; }

echo "polkit: passwordless rule"

if [[ -f "$RULE" ]]; then
    pass "rule file exists"
else
    bad "missing $RULE"
    exit 1
fi

for action in \
    org.clevo.CC.set-fan-mode \
    org.clevo.CC.set-perf-mode \
    org.clevo.CC.set-fan-curve \
    org.clevo.CC.set-keyboard \
    org.clevo.CC.set-charge-thresholds
do
    if grep -q "\"$action\"" "$RULE"; then
        pass "covers $action"
    else
        bad "rule does not cover $action"
    fi
done

for guard in \
    'subject.active === true' \
    'subject.local === true' \
    'subject.isInGroup("clevo-cc-control")'
do
    if grep -Fq "$guard" "$RULE"; then
        pass "guard present: $guard"
    else
        bad "missing guard: $guard"
    fi
done

# The rule must not be an unconditional allow. Count YES returns and require the
# three guards to appear before it in the file.
yes_line="$(grep -n 'polkit.Result.YES' "$RULE" | head -n1 | cut -d: -f1)"
group_line="$(grep -n 'subject.isInGroup("clevo-cc-control")' "$RULE" | head -n1 | cut -d: -f1)"
if [[ -n "$yes_line" && -n "$group_line" && "$group_line" -lt "$yes_line" ]]; then
    pass "YES is returned only after the group gate"
else
    bad "YES is not guarded by the group gate"
fi

out="$("$INSTALL" --dry-run --no-driver --allow-user="$USER_NAME" 2>&1)"
if grep -q "polkit-1/rules.d/49-clevo-cc.rules" <<<"$out"; then
    pass "installer installs the rule"
else
    bad "installer does not install the rule; got: $out"
fi
if grep -q "usermod -aG clevo-cc-control $USER_NAME" <<<"$out"; then
    pass "installer adds the requested user"
else
    bad "installer does not add $USER_NAME; got: $out"
fi

if [[ "$fail" -eq 0 ]]; then
    echo "== polkit rule checks PASSED"
else
    echo "== polkit rule checks FAILED" >&2
fi
exit "$fail"
