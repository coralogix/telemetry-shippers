#!/usr/bin/env bash
# Print one combined release note for the three lockstep standalone charts.
# Usage: standalone-notes.sh <version>
# Identical sections print once; a section with only "Align the chart version" entries
# prints "No changes.". Fails when any of the three CHANGELOGs has no notes for the version.
set -euo pipefail

version="$1"
dir="$(dirname "$0")"
align='^- \[Chore\] Align the chart version with .*No functional changes\.$'

section() {
  local n
  n=$("$dir/changelog-notes.sh" "otel-$1-standalone/CHANGELOG.md" "$version") || exit 1
  # One awk pass over the whole section: an early-exiting grep -q would SIGPIPE under pipefail.
  if A="$align" awk '$0 !~ ENVIRON["A"] && /^[[:space:]]*- / { f = 1 } END { exit !f }' <<<"$n"; then
    printf '%s' "$n"
  else
    printf 'No changes.'
  fi
}
linux=$(section linux)
windows=$(section windows)
macos=$(section macos)

if [ "$linux" = "$windows" ] && [ "$linux" = "$macos" ]; then
  printf '### All platforms (Linux, Windows, macOS)\n%s\n' "$linux"
  exit 0
fi

printf '### Linux\n%s\n\n### Windows\n%s\n\n### macOS\n%s\n' "$linux" "$windows" "$macos"
