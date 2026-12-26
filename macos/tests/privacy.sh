#!/bin/bash
set -euo pipefail
SCRIPT="$(cd "$(dirname "$0")/.." && pwd)/laptopbuddy"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
export HOME="$T/home" LAPTOPBUDDY_HOME="$T/private"
export LAPTOPBUDDY_ICLOUD_ROOT="$T/cloud"
mkdir -p "$HOME" "$T/cloud" "$T/repo/.git" "$T/repo/nested" "$T/worktree"
printf 'gitdir: /synthetic/worktree\n' > "$T/worktree/.git"
# Reject direct paths, nested paths, worktree markers, symlink redirects,
# and a runtime subdirectory redirected into a repository.
for location in "$T/repo/data" "$T/repo/nested/state" "$T/worktree/state"; do
  ! LAPTOPBUDDY_HOME="$location" "$SCRIPT" init
  [ ! -e "$location" ]
done
ln -s "$T/repo" "$T/redirect"
! LAPTOPBUDDY_HOME="$T/redirect/data" "$SCRIPT" init
[ ! -e "$T/repo/data" ]
"$SCRIPT" init
rmdir "$LAPTOPBUDDY_HOME/exports"
ln -s "$T/repo/nested" "$LAPTOPBUDDY_HOME/exports"
! "$SCRIPT" record private-example permanent command example-tool
[ "$(wc -l < "$LAPTOPBUDDY_HOME/desired/tools.tsv")" = 1 ]
rm "$LAPTOPBUDDY_HOME/exports"
mkdir "$LAPTOPBUDDY_HOME/exports"
"$SCRIPT" record private-example permanent command example-tool
# Private exports never enter a working tree, even with an explicit path.
! "$SCRIPT" export "$T/repo/nested"
! "$SCRIPT" export "$T/redirect"
! "$SCRIPT" export "$T/worktree"
[ -z "$(find "$T/repo/nested" -mindepth 1 -print)" ]
# Refuse Git-backed iCloud overrides and retain the local snapshot.
output=$(LAPTOPBUDDY_ICLOUD_ROOT="$T/repo/nested" "$SCRIPT" publish 2>&1)
grep -q 'publication pending' <<< "$output"
[ ! -e "$T/repo/nested/LaptopBuddy" ]
[ -f "$LAPTOPBUDDY_HOME/storage/latest-snapshot" ]
# Running the command FROM a repo is OK; runtime data still stays outside.
(cd "$T/repo" && "$SCRIPT" scan)
[ -f "$LAPTOPBUDDY_HOME/inventory/observed.tsv" ]
printf 'Privacy smoke checks passed.\n'
