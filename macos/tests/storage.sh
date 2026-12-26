#!/bin/bash
set -euo pipefail
SCRIPT="$(cd "$(dirname "$0")/.." && pwd)/laptopbuddy"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
export HOME="$T/home" LAPTOPBUDDY_HOME="$T/local"
export LAPTOPBUDDY_ICLOUD_ROOT="$T/Mock iCloud Drive"
mkdir -p "$HOME"
"$SCRIPT" init
"$SCRIPT" record git permanent command git 'Approved'
snapshot="$LAPTOPBUDDY_HOME/exports/$(cat "$LAPTOPBUDDY_HOME/storage/latest-snapshot")"
[ -f "$snapshot/permanent.tsv" ]
[ ! -e "$LAPTOPBUDDY_ICLOUD_ROOT" ] # Never invent the iCloud root.
"$SCRIPT" record jq evaluating command jq 'Try it'
[ "$snapshot" = "$LAPTOPBUDDY_HOME/exports/$(cat "$LAPTOPBUDDY_HOME/storage/latest-snapshot")" ]
mkdir "$LAPTOPBUDDY_ICLOUD_ROOT"
"$SCRIPT" publish
dest="$LAPTOPBUDDY_ICLOUD_ROOT/LaptopBuddy/${snapshot##*/}"
cmp "$snapshot/permanent.tsv" "$dest/permanent.tsv"
"$SCRIPT" publish
[ "$(find "$LAPTOPBUDDY_HOME/exports" -name permanent.tsv | wc -l)" -eq 1 ]
output=$("$SCRIPT" storage)
grep -q 'matches local data' <<< "$output"
! grep -q '^jq' "$dest/permanent.tsv"
# Promote automatically publishes; demote automatically excludes it in a new revision.
"$SCRIPT" record jq permanent command jq 'Keep'
next="$LAPTOPBUDDY_HOME/exports/$(cat "$LAPTOPBUDDY_HOME/storage/latest-snapshot")"
[ "$snapshot" != "$next" ]
grep -q '^jq' "$next/permanent.tsv"
cmp "$next/permanent.tsv" "$LAPTOPBUDDY_ICLOUD_ROOT/LaptopBuddy/${next##*/}/permanent.tsv"
"$SCRIPT" record jq one-off command jq 'Not permanent'
latest="$LAPTOPBUDDY_HOME/exports/$(cat "$LAPTOPBUDDY_HOME/storage/latest-snapshot")"
[ "$latest" != "$snapshot" ] && [ "$latest" != "$next" ]
! grep -q '^jq' "$latest/permanent.tsv"
# Conflict is not overwritten. Local snapshot remains useful.
cloud="$LAPTOPBUDDY_ICLOUD_ROOT/LaptopBuddy/${latest##*/}/permanent.tsv"
printf 'conflict\n' > "$cloud"
output=$("$SCRIPT" publish 2>&1)
grep -q 'publication pending' <<< "$output"
grep -q '^conflict$' "$cloud"
grep -q '^git' "$latest/permanent.tsv"
# Fresh unattended bootstrap must not publish a competing baseline over
# existing recovery snapshots. The interactive path is a deliberate choice.
mkdir -p "$T/bin"
cat > "$T/bin/xcode-select" <<'MOCK'
#!/bin/bash
exit 1
MOCK
chmod +x "$T/bin/xcode-select"
export PATH="$T/bin:$PATH"
fresh="$T/fresh"
! LAPTOPBUDDY_HOME="$fresh" "$SCRIPT" bootstrap </dev/null
[ "$(wc -l < "$fresh/desired/tools.tsv")" -eq 1 ]
[ ! -e "$fresh/storage/latest-snapshot" ]
# A blocked destination (file instead of directory) still preserves local state.
export LAPTOPBUDDY_HOME="$T/blocked-local" LAPTOPBUDDY_ICLOUD_ROOT="$T/blocked-cloud"
mkdir "$LAPTOPBUDDY_ICLOUD_ROOT"
touch "$LAPTOPBUDDY_ICLOUD_ROOT/LaptopBuddy"
"$SCRIPT" init
"$SCRIPT" record git permanent command git
[ -f "$LAPTOPBUDDY_HOME/storage/latest-snapshot" ]
[ -f "$LAPTOPBUDDY_ICLOUD_ROOT/LaptopBuddy" ]
echo 'Storage smoke checks passed.'
