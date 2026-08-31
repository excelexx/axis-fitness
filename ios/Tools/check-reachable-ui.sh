#!/usr/bin/env bash
#
# Every SwiftUI screen the app defines is referenced from somewhere else.
#
# WHY THIS EXISTS
#
# `VaultBackupView` was built, documented, covered by 40 executed checks through
# the APIs behind it, type-checked by `check-surfaces-ui.sh`, and recorded in
# brownfield/STATE.md as **Built.** It was also presented by nothing. The one
# Backup entry in You still went to a screen that exported face history only, so
# the data-loss gap the whole durability effort existed to close was still open
# in the shipped app -- while seven gates ran green.
#
# That is the precise limit of a gate that reads source: `check-surfaces-ui.sh`
# proved the screen COMPILES. Nothing proved anyone could REACH it. A test that
# constructs a view cannot tell the difference either, because constructing it
# is what the test does.
#
# WHAT IT CHECKS
#
# For every `struct <name>View: View` under Axis/, that the name is mentioned
# somewhere other than its own declaration -- in any file, its own included,
# since a screen presented by a container beside it is properly reached.
#
# That is a weak claim on purpose. It cannot follow a navigation graph, and any
# mention satisfies it. It is still exactly the claim that was false here, and
# it costs one grep.
#
# A screen that is deliberately not yet wired opts out by name in UNREACHABLE
# below, which forces the intent to be written down rather than assumed.
set -euo pipefail
cd "$(dirname "$0")/.."

# Deliberately not presented, with the reason. Empty is the goal.
UNREACHABLE=(
  # "SomeView"   # why
)

fail=0
checked=0

while IFS= read -r line; do
  file=${line%%:*}
  name=$(printf '%s\n' "$line" | sed -n 's/.*struct \([A-Za-z0-9_]*View\)[[:space:]]*:.*/\1/p')
  [ -n "$name" ] || continue

  skip=0
  for allowed in ${UNREACHABLE[@]+"${UNREACHABLE[@]}"}; do
    [ "$name" = "$allowed" ] && skip=1
  done
  [ "$skip" -eq 1 ] && continue

  checked=$((checked + 1))
  # Every mention anywhere, minus the declaration itself. A call site, a route,
  # a preview, or a test all count.
  mentions=$(grep -rho --include='*.swift' "\b$name\b" Axis AxisTests | wc -l | tr -d ' ')
  if [ "$mentions" -le 1 ]; then
    echo "  FAIL  $name is declared in $file and constructed nowhere"
    fail=$((fail + 1))
  fi
done < <(grep -rn --include='*.swift' -E '^\s*(public )?struct [A-Za-z0-9_]*View\s*:' Axis)

if [ "$fail" -gt 0 ]; then
  echo
  echo "$fail unreachable screen(s) of $checked."
  echo "A screen nothing presents is not shipped, however well it compiles."
  exit 1
fi

echo "OK — all $checked screens are constructed somewhere."
echo "Not covered: whether the reference is on a path a person can walk."
