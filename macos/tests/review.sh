#!/bin/bash
set -euo pipefail
SCRIPT="$(cd "$(dirname "$0")/.." && pwd)/laptopbuddy"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
export HOME="$T/home" LAPTOPBUDDY_HOME="$T/private" LAPTOPBUDDY_ICLOUD_ROOT="$T/cloud"
mkdir -p "$HOME" "$T/cloud"
"$SCRIPT" init
# The cached inventory is a synthetic fixture, independent of host apps.
printf 'application\tExample App\napplication\tExample-App\ncommand\texample-tool\ncommand\tother-tool\ncommand\ttrial-tool\n' > "$LAPTOPBUDDY_HOME/inventory/observed.tsv"
"$SCRIPT" record trial evaluating command trial-tool 'Original note'
output=$(printf '1\n2\n3\n4\n1\n' | "$SCRIPT" review --last-scan)
grep -q '5 decision(s) updated' <<< "$output"
# ID collisions caused by normalized application names are handled.
grep -q $'^application-example-app\tpermanent\tapplication\tExample App' "$LAPTOPBUDDY_HOME/desired/tools.tsv"
grep -q $'^application-example-app-2\tevaluating\tapplication\tExample-App' "$LAPTOPBUDDY_HOME/desired/tools.tsv"
grep -q $'^command-example-tool\tone-off' "$LAPTOPBUDDY_HOME/desired/tools.tsv"
grep -q $'^command-other-tool\tignored' "$LAPTOPBUDDY_HOME/desired/tools.tsv"
grep -q $'^trial\tpermanent\tcommand\ttrial-tool\tOriginal note' "$LAPTOPBUDDY_HOME/desired/tools.tsv"
snapshot="$LAPTOPBUDDY_HOME/exports/$(cat "$LAPTOPBUDDY_HOME/storage/latest-snapshot")"
[ "$(wc -l < "$snapshot/permanent.tsv")" = 3 ]
cmp "$snapshot/permanent.tsv" "$LAPTOPBUDDY_ICLOUD_ROOT/LaptopBuddy/${snapshot##*/}/permanent.tsv"
# Later review shows the evaluating item, skips classified entries, and
# retains all prior decisions on quit or EOF.
output=$(printf 'q\n' | "$SCRIPT" review --last-scan)
grep -q 'Example-App \[evaluating\]' <<< "$output"
grep -q '0 decision(s) updated' <<< "$output"
! grep -q 'example-tool \[' <<< "$output"
output=$(printf '1\n' | "$SCRIPT" review --last-scan)
grep -q '1 decision(s) updated' <<< "$output"
grep -q $'^application-example-app-2\tpermanent' "$LAPTOPBUDDY_HOME/desired/tools.tsv"
output=$("$SCRIPT" review --last-scan </dev/null)
grep -q 'Nothing needs review' <<< "$output"
echo 'Review smoke checks passed.'
