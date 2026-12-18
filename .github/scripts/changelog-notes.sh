#!/usr/bin/env bash
# Print the release notes of one version from a CHANGELOG.
# Usage: changelog-notes.sh <CHANGELOG.md> <version>
# Matches "## [X]" (keep-a-changelog) and "### vX / date" headings, and stops at the
# next heading of the same or higher level. Fails when the section has no "- " entry.
set -euo pipefail

changelog="$1"
version="$2"

notes=$(awk -v v="$version" '
  /^#+ / { lvl = index($0, " ") - 1
           if (found && lvl <= found) exit
           if (!found && (index($0, " [" v "]") || index($0, " v" v " "))) { found = lvl; next } }
  found
' "$changelog")

if ! grep -qE '^[[:space:]]*- ' <<<"$notes"; then
  echo "::error::No release notes for ${version} in ${changelog}" >&2
  exit 1
fi

printf '%s\n' "$notes"
