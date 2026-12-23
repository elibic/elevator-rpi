#!/usr/bin/env bash
# Are the shared files of this skill the same in every repository?
# usage: check_copies.sh [other repository folders...]   (default: every sibling folder that has the skill)
set -u
here="$(cd "$(dirname "$0")/.." && pwd)"
repo="$(cd "$here/../../.." && pwd)"
others=("$@")
if [ ${#others[@]} -eq 0 ]; then
  for d in "$(dirname "$repo")"/*/; do
    d="${d%/}"
    [ "$d" != "$repo" ] && [ -f "$d/.claude/skills/device-qa/SKILL.md" ] && others+=("$d")
  done
fi
[ ${#others[@]} -eq 0 ] && { echo "no other copy found next to $repo; pass the folders as arguments"; exit 2; }
bad=0
for o in "${others[@]}"; do
  t="$o/.claude/skills/device-qa"
  [ -d "$t" ] || { echo "MISSING  $o has no device-qa skill"; bad=1; continue; }
  same=1
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    if ! cmp -s <(tr -d '\r' < "$here/$f") <(tr -d '\r' < "$t/$f" 2>/dev/null); then
      echo "DIFFERS  $(basename "$o"): $f"; same=0; bad=1
    fi
  done < <(tr -d '\r' < "$here/SHARED")
  [ $same -eq 1 ] && echo "same     $(basename "$o")"
done
exit $bad
