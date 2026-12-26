#!/bin/bash
set -euo pipefail
SCRIPT="$(cd "$(dirname "$0")/.." && pwd)/laptopbuddy"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
export HOME="$T/home" LAPTOPBUDDY_HOME="$T/state"
mkdir -p "$HOME/Applications/Test App.app" "$T/bin" "$T/cloud" "$T/developer/usr/bin"
export MOCK_DEV_DIR="$T/developer"
cat > "$MOCK_DEV_DIR/usr/bin/git" <<'MOCK'
#!/bin/bash
printf 'git version mock\n'
MOCK
chmod +x "$MOCK_DEV_DIR/usr/bin/git"
export PATH="$T/bin:$PATH"
cat > "$T/bin/xcode-select" <<'MOCK'
#!/bin/bash
[ "$1" = -p ] && printf '%s\n' "$MOCK_DEV_DIR"
MOCK
cat > "$T/bin/brew" <<'MOCK'
#!/bin/bash
case "$*" in 'list --formula') printf 'jq\nrg\n';; 'list --cask') printf 'test-app\n';; *) exit 1;; esac
MOCK
chmod +x "$T/bin/"*
"$SCRIPT" init
"$SCRIPT" record devtools permanent apple command-line-tools 'Source control'
"$SCRIPT" record jq evaluating brew-formula jq 'Evaluate JSON'
"$SCRIPT" record rg one-off brew-formula rg 'Temporary use'
"$SCRIPT" record missing permanent manual tool 'Manual installation'
"$SCRIPT" scan
output=$("$SCRIPT" status)
grep -q 'evaluating.*brew-formula:jq' <<< "$output"
grep -q 'one-off.*brew-formula:rg' <<< "$output"
grep -q 'unclassified.*application:Test App' <<< "$output"
grep -q 'manual:tool' <<< "$output"
"$SCRIPT" export "$T/cloud"
snapshot=$(find "$T/cloud" -name permanent.tsv)
grep -q '^devtools' "$snapshot"
! grep -q '^jq' "$snapshot"
! grep -q '^rg' "$snapshot"
! "$SCRIPT" import "$snapshot"
LAPTOPBUDDY_HOME="$T/new" "$SCRIPT" init
LAPTOPBUDDY_HOME="$T/new" "$SCRIPT" import "$snapshot"
cmp "$snapshot" "$T/new/desired/tools.tsv"
! "$SCRIPT" record duplicate permanent apple command-line-tools
"$SCRIPT" record jq permanent brew-formula jq 'Keep'
grep -q $'^jq\tpermanent' "$T/state/desired/tools.tsv"
"$SCRIPT" init
grep -q $'^jq\tpermanent' "$T/state/desired/tools.tsv"
echo 'Smoke checks passed.'
