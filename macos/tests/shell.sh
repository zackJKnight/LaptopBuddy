#!/bin/bash
set -euo pipefail
SCRIPT="$(cd "$(dirname "$0")/.." && pwd)/laptopbuddy"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
export HOME="$T/home" LAPTOPBUDDY_HOME="$T/state"
export LAPTOPBUDDY_ICLOUD_ROOT="$T/cloud"
mkdir -p "$HOME" "$T/bin" "$T/dev/usr/bin" "$T/cloud"
export PATH="$T/bin:$PATH" MOCK_DEV_DIR="$T/dev"
cat > "$T/bin/xcode-select" <<'MOCK'
#!/bin/bash
[ "$1" = -p ] && printf '%s\n' "$MOCK_DEV_DIR"
MOCK
cat > "$T/dev/usr/bin/git" <<'MOCK'
#!/bin/bash
printf 'git version mock\n'
MOCK
chmod +x "$T/bin/xcode-select" "$T/dev/usr/bin/git"
printf 'export ORIGINAL=preserved\n' > "$HOME/.zshrc"
cp "$HOME/.zshrc" "$T/original"
"$SCRIPT" bootstrap
[ "$(grep -Fc '# >>> LaptopBuddy managed zsh >>>' "$HOME/.zshrc")" = 1 ]
cmp "$T/original" "$(find "$LAPTOPBUDDY_HOME/local/backups" -name 'zshrc.*')"
cp "$HOME/.zshrc" "$T/profile"
"$SCRIPT" bootstrap
cmp "$T/profile" "$HOME/.zshrc"
/bin/zsh -ic '[[ $ORIGINAL = preserved && $path[1] = "$HOME/.local/bin" ]]'
snapshot="$LAPTOPBUDDY_HOME/exports/$(cat "$LAPTOPBUDDY_HOME/storage/latest-snapshot")"
[ -f "$snapshot/zsh.zsh" ]
[ -f "$snapshot/manifest.sha256" ]
cat > "$T/bin/editor" <<'MOCK'
#!/bin/bash
printf 'export LAPTOPBUDDY_TEST=trial\n' >> "$1"
MOCK
chmod +x "$T/bin/editor"
VISUAL="$T/bin/editor" "$SCRIPT" shell try
/bin/zsh -ic '[[ $LAPTOPBUDDY_TEST = trial ]]'
"$SCRIPT" publish
[ "$snapshot" = "$LAPTOPBUDDY_HOME/exports/$(cat "$LAPTOPBUDDY_HOME/storage/latest-snapshot")" ]
! grep -q LAPTOPBUDDY_TEST "$snapshot/zsh.zsh"
"$SCRIPT" shell discard
/bin/zsh -ic '[[ -z ${LAPTOPBUDDY_TEST:-} ]]'
VISUAL="$T/bin/editor" "$SCRIPT" shell try
"$SCRIPT" shell promote
next="$LAPTOPBUDDY_HOME/exports/$(cat "$LAPTOPBUDDY_HOME/storage/latest-snapshot")"
[ "$next" != "$snapshot" ]
grep -q LAPTOPBUDDY_TEST "$next/zsh.zsh"
cmp "$next/zsh.zsh" "$LAPTOPBUDDY_ICLOUD_ROOT/LaptopBuddy/${next##*/}/zsh.zsh"
[ ! -e "$LAPTOPBUDDY_HOME/local/zsh.trial.zsh" ]
/bin/zsh -ic '[[ $LAPTOPBUDDY_TEST = trial ]]'
# Code cannot be imported unattended. Incomplete or altered snapshots fail.
LAPTOPBUDDY_HOME="$T/new" "$SCRIPT" init
! LAPTOPBUDDY_HOME="$T/new" "$SCRIPT" import "$next/permanent.tsv" </dev/null
[ ! -e "$T/new/desired/zsh.zsh" ]
cp -R "$next" "$T/altered"
printf '# changed\n' >> "$T/altered/zsh.zsh"
! LAPTOPBUDDY_HOME="$T/new" "$SCRIPT" import "$T/altered/permanent.tsv" </dev/null
[ "$(wc -l < "$T/new/desired/tools.tsv")" = 1 ]
# A syntax-invalid trial cannot replace the live trial or approved config.
printf '#!/bin/bash\nprintf "if then\\n" >> "$1"\n' > "$T/bin/bad-editor"
chmod +x "$T/bin/bad-editor"
! VISUAL="$T/bin/bad-editor" "$SCRIPT" shell try
[ ! -e "$LAPTOPBUDDY_HOME/local/zsh.trial.zsh" ]
printf 'Shell smoke checks passed.\n'
