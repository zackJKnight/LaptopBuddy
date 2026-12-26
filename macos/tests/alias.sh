#!/bin/bash
set -euo pipefail
SCRIPT="$(cd "$(dirname "$0")/.." && pwd)/laptopbuddy"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
# Spaces in the home directory must not break alias expansion.
export HOME="$T/test home" LAPTOPBUDDY_HOME="$T/state" LAPTOPBUDDY_ICLOUD_ROOT="$T/cloud"
mkdir -p "$HOME" "$T/cloud"
export EXPECTED_VERSION=$("$SCRIPT" version)
# Simulate BSD awk's rejection of literal newlines in -v assignments.
# This catches regressions even on Linux's more permissive awk.
export REAL_AWK=$(command -v awk)
mkdir -p "$T/bin"
cat > "$T/bin/awk" <<'AWK'
#!/bin/bash
previous=
for arg in "$@"; do
  if [ "$previous" = -v ]; then
    case "$arg" in *$'\n'*) echo 'BSD awk rejects newline in variable assignment' >&2; exit 2;; esac
  fi
  previous=$arg
done
exec "$REAL_AWK" "$@"
AWK
chmod +x "$T/bin/awk"
export PATH="$T/bin:$PATH"
"$SCRIPT" init
# An actual pre-alias managed block, with unrelated content on both sides.
cat > "$HOME/.zshrc" <<'PROFILE'
export BEFORE=preserved
# >>> LaptopBuddy managed zsh >>>
typeset -U path PATH
path=("$HOME/.local/bin" "${path[@]}")
if [[ -r "${LAPTOPBUDDY_HOME:-$HOME/.laptopbuddy}/local/zsh.trial.zsh" ]]; then
  source "${LAPTOPBUDDY_HOME:-$HOME/.laptopbuddy}/local/zsh.trial.zsh"
elif [[ -r "${LAPTOPBUDDY_HOME:-$HOME/.laptopbuddy}/desired/zsh.zsh" ]]; then
  source "${LAPTOPBUDDY_HOME:-$HOME/.laptopbuddy}/desired/zsh.zsh"
fi
# <<< LaptopBuddy managed zsh <<<
export AFTER=preserved
PROFILE
cp "$HOME/.zshrc" "$T/original"
"$SCRIPT" shell setup
cmp "$SCRIPT" "$HOME/.local/bin/laptopbuddy"
[ -x "$HOME/.local/bin/laptopbuddy" ]
cmp "$T/original" "$(find "$LAPTOPBUDDY_HOME/local/backups" -name 'zshrc.*')"
[ "$(grep -c '^alias laptopbuddy=' "$HOME/.zshrc")" = 1 ]
[ "$(grep -Fc '# >>> LaptopBuddy managed zsh >>>' "$HOME/.zshrc")" = 1 ]
# The only new profile line is the alias; existing content is intact.
grep -v '^alias laptopbuddy=' "$HOME/.zshrc" > "$T/without-alias"
cmp "$T/original" "$T/without-alias"
# Verify real interactive/login zsh can run the alias even after PATH is reset.
/bin/zsh -lic '[[ $BEFORE = preserved && $AFTER = preserved ]] && alias laptopbuddy >/dev/null && path=(/usr/bin /bin) && [[ "$(laptopbuddy version)" = "$EXPECTED_VERSION" ]]'
cp "$HOME/.zshrc" "$T/profile"
"$HOME/.local/bin/laptopbuddy" shell setup
cmp "$T/profile" "$HOME/.zshrc"
[ "$(find "$LAPTOPBUDDY_HOME/local/backups" -name 'zshrc.*' | wc -l)" -eq 1 ]
# Modified managed blocks are not overwritten.
awk '/^# <<< LaptopBuddy managed zsh <<</ {print "# user edit"} {print}' "$HOME/.zshrc" > "$T/modified"
cp "$T/modified" "$HOME/.zshrc"
! "$SCRIPT" shell setup
cmp "$T/modified" "$HOME/.zshrc"
echo 'Alias migration and login-shell smoke checks passed.'
