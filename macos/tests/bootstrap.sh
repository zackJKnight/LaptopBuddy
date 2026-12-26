#!/bin/bash
set -euo pipefail
SCRIPT="$(cd "$(dirname "$0")/.." && pwd)/laptopbuddy"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
export HOME="$T/home" LAPTOPBUDDY_HOME="$T/state"
export MOCK_DEV_DIR="$T/developer" MOCK_REQUESTS="$T/requests"
mkdir -p "$HOME" "$T/bin"
export PATH="$T/bin:$PATH"
cat > "$T/bin/xcode-select" <<'MOCK'
#!/bin/bash
case "$1" in
  -p) [ -d "$MOCK_DEV_DIR" ] || exit 1; printf '%s\n' "$MOCK_DEV_DIR";;
  --install) printf 'request\n' >> "$MOCK_REQUESTS"; [ "${MOCK_INSTALL_FAIL:-0}" = 0 ];;
  *) exit 1;;
esac
MOCK
chmod +x "$T/bin/xcode-select"
pending() {
  local rc=0
  "$SCRIPT" "$@" || rc=$?
  [ "$rc" = 75 ] || { echo "Expected pending status 75, got $rc"; exit 1; }
}
"$SCRIPT" bootstrap --plan
[ ! -e "$LAPTOPBUDDY_HOME" ] && [ ! -e "$MOCK_REQUESTS" ]
pending bootstrap
[ -f "$LAPTOPBUDDY_HOME/bootstrap/devtools.pending" ]
grep -q $'^devtools\tpermanent\tapple\tcommand-line-tools\t' "$LAPTOPBUDDY_HOME/desired/tools.tsv"
[ "$(wc -l < "$MOCK_REQUESTS")" -eq 1 ]
pending bootstrap
[ "$(wc -l < "$MOCK_REQUESTS")" -eq 1 ]
pending bootstrap --retry
[ "$(wc -l < "$MOCK_REQUESTS")" -eq 2 ]
mkdir -p "$MOCK_DEV_DIR/usr/bin"
# Selected developer directory alone is not sufficient.
pending bootstrap
[ "$(wc -l < "$MOCK_REQUESTS")" -eq 2 ]
cat > "$MOCK_DEV_DIR/usr/bin/git" <<'MOCK'
#!/bin/bash
[ "$1" = --version ] && printf 'git version mock\n'
MOCK
chmod +x "$MOCK_DEV_DIR/usr/bin/git"
"$SCRIPT" bootstrap
[ ! -e "$LAPTOPBUDDY_HOME/bootstrap/devtools.pending" ]
grep -q $'^apple\tcommand-line-tools$' "$LAPTOPBUDDY_HOME/inventory/observed.tsv"
"$SCRIPT" bootstrap
[ "$(wc -l < "$MOCK_REQUESTS")" -eq 2 ]
[ "$(grep -c '^devtools' "$LAPTOPBUDDY_HOME/desired/tools.tsv")" -eq 1 ]
# Existing non-permanent decisions must not be overwritten.
export LAPTOPBUDDY_HOME="$T/conflict"
"$SCRIPT" init
"$SCRIPT" record devtools evaluating apple command-line-tools 'User decision'
! "$SCRIPT" bootstrap
grep -q $'^devtools\tevaluating' "$LAPTOPBUDDY_HOME/desired/tools.tsv"
[ "$(wc -l < "$MOCK_REQUESTS")" -eq 2 ]
# Installation failure is not reported as pending or success.
export LAPTOPBUDDY_HOME="$T/failure"
export MOCK_DEV_DIR="$T/nonexistent" MOCK_INSTALL_FAIL=1
! "$SCRIPT" bootstrap
[ ! -e "$LAPTOPBUDDY_HOME/bootstrap/devtools.pending" ]
echo 'Bootstrap smoke checks passed.'
