#!/bin/bash
set -euo pipefail
SCRIPT="$(cd "$(dirname "$0")/.." && pwd)/laptopbuddy"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
# Spaces in the home directory must not break alias expansion.
export HOME="$T/test home" LAPTOPBUDDY_HOME="$T/state" LAPTOPBUDDY_ICLOUD_ROOT="$T/cloud"
mkdir -p "$HOME" "$T/cloud"
export EXPECTED_VERSION=$("$SCRIPT" version)
"$SCRIPT" init
# The migration must not invoke awk at all.
export REAL_AWK=$(command -v awk)
mkdir -p "$T/bin"
cat > "$T/bin/awk" <<'AWK'
#!/bin/bash
echo 'Unexpected awk invocation in alias migration' >&2
exit 2
AWK
chmod +x "$T/bin/awk"
export PATH="$T/bin:$PATH"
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
PROFILE
printf 'export AFTER=preserved' >> "$HOME/.zshrc"
cp "$HOME/.zshrc" "$T/original"
"$SCRIPT" setup
cmp "$SCRIPT" "$HOME/.local/bin/laptopbuddy"
[ -x "$HOME/.local/bin/laptopbuddy" ]
cmp "$T/original" "$(find "$LAPTOPBUDDY_HOME/local/backups" -name 'zshrc.*')"
[ "$(grep -c '^alias laptopbuddy=' "$HOME/.zshrc")" = 1 ]
[ "$(grep -Fc '# >>> LaptopBuddy managed zsh >>>' "$HOME/.zshrc")" = 1 ]
# The only new profile line is the alias; existing content is intact.
while :; do
  terminated=1
  IFS= read -r line || terminated=0
  [ "$terminated" = 1 ] || [ -n "$line" ] || break
  case "$line" in 'alias laptopbuddy='*) :;; *)
    if [ "$terminated" = 1 ]; then printf '%s\n' "$line"; else printf '%s' "$line"; fi;;
  esac
  [ "$terminated" = 1 ] || break
done < "$HOME/.zshrc" > "$T/without-alias"
cmp "$T/original" "$T/without-alias"
# Verify real interactive/login zsh can run the alias even after PATH is reset.
/bin/zsh -lic '[[ $BEFORE = preserved && $AFTER = preserved ]] && alias laptopbuddy >/dev/null && path=(/usr/bin /bin) && [[ "$(laptopbuddy version)" = "$EXPECTED_VERSION" ]]'
cp "$HOME/.zshrc" "$T/profile"
"$HOME/.local/bin/laptopbuddy" shell setup
# Test the simple command through a real login shell, even if "shell"
# is a global zsh alias that would interfere with the old spelling.
/bin/zsh -lic 'alias -g shell=""; laptopbuddy setup'
if "$SCRIPT" setup unexpected; then
  echo "setup accepted unexpected arguments" >&2
  exit 1
fi
cmp "$T/profile" "$HOME/.zshrc"
[ "$(find "$LAPTOPBUDDY_HOME/local/backups" -name 'zshrc.*' | wc -l)" -eq 1 ]
# Modified managed blocks are not overwritten.
"$REAL_AWK" '/^# <<< LaptopBuddy managed zsh <<</ {print "# user edit"} {print}' "$HOME/.zshrc" > "$T/modified"
cp "$T/modified" "$HOME/.zshrc"
if "$SCRIPT" setup; then
  echo "setup accepted a modified managed block" >&2
  exit 1
fi
cmp "$T/modified" "$HOME/.zshrc"
echo 'Alias migration and login-shell smoke checks passed.'
