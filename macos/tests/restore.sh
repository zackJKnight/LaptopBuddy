#!/bin/bash
set -euo pipefail
SCRIPT="$(cd "$(dirname "$0")/.." && pwd)/laptopbuddy"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
export HOME="$T/home" LAPTOPBUDDY_HOME="$T/private" LAPTOPBUDDY_ICLOUD_ROOT="$T/cloud"
export MOCK_BREW_FORMULAE="$T/formulae" MOCK_BREW_CASKS="$T/casks" MOCK_PORTS="$T/ports"
export MOCK_INSTALLS="$T/installs" MOCK_DEV_DIR="$T/dev"
mkdir -p "$HOME/Applications/Existing App.app" "$T/cloud" "$T/bin" "$T/dev/usr/bin"
printf 'existing-formula\n' > "$MOCK_BREW_FORMULAE"
touch "$MOCK_BREW_CASKS" "$MOCK_PORTS" "$MOCK_INSTALLS"
export PATH="$T/bin:$PATH"
cat > "$T/bin/xcode-select" <<'MOCK'
#!/bin/bash
[ "$1" = -p ] && printf '%s\n' "$MOCK_DEV_DIR"
MOCK
cat > "$T/dev/usr/bin/git" <<'MOCK'
#!/bin/bash
printf 'git version synthetic\n'
MOCK
cat > "$T/bin/brew" <<'MOCK'
#!/bin/bash
set -e
case "$1 $2" in
  'list --formula') cat "$MOCK_BREW_FORMULAE";;
  'list --cask') cat "$MOCK_BREW_CASKS";;
  'install --formula'|'install --cask')
    [ "$#" = 3 ] && [ "$HOMEBREW_NO_AUTO_UPDATE" = 1 ] && [ "$HOMEBREW_NO_INSTALL_UPGRADE" = 1 ] && [ "$HOMEBREW_NO_INSTALL_CLEANUP" = 1 ]
    printf 'brew %s %s\n' "$2" "$3" >> "$MOCK_INSTALLS"
    [ "$3" != failed-formula ] || exit 3
    [ "$3" != unobserved-formula ] || exit 0
    if [ "$2" = --formula ]; then printf '%s\n' "$3" >> "$MOCK_BREW_FORMULAE"
    else printf '%s\n' "$3" >> "$MOCK_BREW_CASKS"; fi;;
  *) exit 1;;
esac
MOCK
cat > "$T/bin/port" <<'MOCK'
#!/bin/bash
set -e
case "$1 $2" in
  '-q installed') awk '{print $1 " @1.0_0 (active)"}' "$MOCK_PORTS";;
  '-q info') [ "$#" = 6 ] && [ "$6" = new-port ] && printf '%s\n' "$6";;
  'install new-port') printf 'port %s\n' "$2" >> "$MOCK_INSTALLS"; printf '%s\n' "$2" >> "$MOCK_PORTS";;
  *) exit 1;;
esac
MOCK
cat > "$T/bin/sudo" <<'MOCK'
#!/bin/bash
[ "${1:-}" != -n ] || shift
exec "$@"
MOCK
chmod +x "$T/bin/"* "$T/dev/usr/bin/git"
"$SCRIPT" init
record() { LAPTOPBUDDY_DEFER_PUBLISH=1 "$SCRIPT" record "$@"; }
record existing permanent brew-formula existing-formula
record formula permanent brew-formula new-formula
record cask permanent brew-cask new-cask
record port permanent macports new-port
record trial evaluating brew-formula trial-formula
record temporary one-off brew-formula temporary-formula
record ignored ignored macports ignored-port
record app permanent application 'Existing App'
record manual-app permanent application 'Missing Example App'
record invalid permanent brew-formula '--bad-option'
record tap permanent brew-formula 'third-party/example/formula'
record invalid-port permanent macports all
output=$("$SCRIPT" restore)
grep -q 'Install: formula' <<< "$output"
grep -q 'Install: cask' <<< "$output"
grep -q 'Install: port' <<< "$output"
grep -q 'Present: existing' <<< "$output"
grep -q 'Manual: manual-app' <<< "$output"
grep -q 'Manual: invalid-port' <<< "$output"
! grep -q 'trial-formula' <<< "$output"
[ ! -s "$MOCK_INSTALLS" ]
# Bootstrap on a noninteractive terminal offers a plan, never silently installs.
output=$("$SCRIPT" bootstrap </dev/null)
grep -q 'Noninteractive bootstrap' <<< "$output"
[ ! -s "$MOCK_INSTALLS" ]
cp "$LAPTOPBUDDY_HOME/desired/tools.tsv" "$T/approved"
output=$("$SCRIPT" restore --apply </dev/null)
grep -q 'Observed: formula' <<< "$output"
grep -q 'Observed: cask' <<< "$output"
grep -q 'Observed: port' <<< "$output"
[ "$(wc -l < "$MOCK_INSTALLS")" = 3 ]
cmp "$T/approved" "$LAPTOPBUDDY_HOME/desired/tools.tsv"
"$SCRIPT" restore --apply </dev/null
[ "$(wc -l < "$MOCK_INSTALLS")" = 3 ]
# Exit success without observation and installer failure are both failures.
record failed permanent brew-formula failed-formula
record unobserved permanent brew-formula unobserved-formula
rc=0
output=$("$SCRIPT" restore --apply </dev/null 2>&1) || rc=$?
[ "$rc" = 1 ]
grep -q 'Installation failed or was cancelled for failed' <<< "$output"
grep -q 'Not observed: unobserved' <<< "$output"
[ "$(wc -l < "$MOCK_INSTALLS")" = 5 ]
# Only permanent intent was used.
! grep -Eq 'trial-formula|temporary-formula|ignored-port|--bad-option|third-party|all$' "$MOCK_INSTALLS"
echo 'Restore smoke checks passed.'
