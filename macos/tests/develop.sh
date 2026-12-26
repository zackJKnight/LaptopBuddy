#!/bin/bash
set -euo pipefail
SCRIPT="$(cd "$(dirname "$0")/.." && pwd)/laptopbuddy"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
export HOME="$T/home" LAPTOPBUDDY_HOME="$T/state" LAPTOPBUDDY_ICLOUD_ROOT="$T/cloud"
export MOCK_NODE="$T/node" MOCK_LOG="$T/calls" SCRIPT
mkdir -p "$HOME/Applications/Visual Studio Code.app/Contents/Resources/app/bin" "$T/bin" "$T/cloud"
touch "$MOCK_LOG"
export PATH="$T/bin:$PATH"
printf '#!/bin/bash\nexit 0\n' > "$HOME/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code"
cat > "$T/bin/port" <<'MOCK'
#!/bin/bash
case "$1 $2" in
  '-q installed') [ ! -f "$MOCK_NODE.port" ] || printf 'fnm @1.39.0_0 (active)\n';;
  '-q info') printf 'fnm\n';;
  'install fnm') printf 'port fnm\n' >> "$MOCK_LOG"; touch "$MOCK_NODE.port";;
  *) exit 1;;
esac
MOCK
cat > "$T/bin/fnm" <<'MOCK'
#!/bin/bash
case "$1" in
  exec) [ -f "$MOCK_NODE" ] && [ "$2" = "--using=default" ] && cat "$MOCK_NODE";;
  install) printf 'fnm install %s\n' "$2" >> "$MOCK_LOG";;
  default) printf 'fnm default %s\n' "$2" >> "$MOCK_LOG"; printf 'v%s.1.2\n' "$2" > "$MOCK_NODE";;
  env) printf ':\n';;
  *) exit 1;;
esac
MOCK
cat > "$T/bin/sudo" <<'MOCK'
#!/bin/bash
[ "${1:-}" != -n ] || shift
exec "$@"
MOCK
chmod +x "$T/bin/"* "$HOME/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code"
"$SCRIPT" init
"$SCRIPT" record experiment evaluating macports example
# A PTY is needed to exercise the real interactive confirmation flow.
run_develop() {
  INPUT="$1" python3 - <<'PY'
import errno, os, pty, subprocess, sys
master, slave = pty.openpty()
p = subprocess.Popen([os.environ["SCRIPT"], "develop"], stdin=slave, stdout=slave, stderr=slave)
os.close(slave)
os.write(master, os.environ["INPUT"].encode())
while True:
    try:
        data = os.read(master, 65536)
    except OSError as e:
        if e.errno == errno.EIO:
            break
        raise
    if not data:
        break
    sys.stdout.buffer.write(data)
os.close(master)
sys.exit(p.wait())
PY
}
# Decline recording.
run_develop $'\n\nn\n' > "$T/declined"
[ "$(wc -l < "$LAPTOPBUDDY_HOME/desired/tools.tsv")" -eq 2 ]
[ ! -e "$HOME/.zshrc" ]
# Save permanent intent, but defer installation.
run_develop $'\n\ny\nn\n' > "$T/approved"
grep -q 'Package installation deferred' "$T/approved"
grep -q $'package-manager\tpermanent\tofficial\tmacports' "$LAPTOPBUDDY_HOME/desired/tools.tsv"
grep -q $'node\tpermanent\tfnm-node\t24' "$LAPTOPBUDDY_HOME/desired/tools.tsv"
[ "$(wc -l < "$LAPTOPBUDDY_HOME/desired/tools.tsv")" -eq 7 ]
[ ! -s "$MOCK_LOG" ]
snapshot="$LAPTOPBUDDY_HOME/exports/$(cat "$LAPTOPBUDDY_HOME/storage/latest-snapshot")"
cmp "$snapshot/permanent.tsv" "$LAPTOPBUDDY_ICLOUD_ROOT/LaptopBuddy/${snapshot##*/}/permanent.tsv"
if grep -q experiment "$snapshot/permanent.tsv"; then exit 1; fi
grep -q 'fnm env --shell zsh --use-on-cd' "$snapshot/zsh.zsh"
# Retry is idempotent. Existing intent and shell file are unchanged.
cp "$LAPTOPBUDDY_HOME/desired/tools.tsv" "$T/register"
run_develop $'\n\ny\nn\n' > "$T/retry"
cmp "$T/register" "$LAPTOPBUDDY_HOME/desired/tools.tsv"
[ "$(cat "$LAPTOPBUDDY_HOME/storage/latest-snapshot")" = "${snapshot##*/}" ]
# Avoid real installer calls on any host by demoting the official PWsh installer
# for this test; verify the actual package and Node orchestration.
"$SCRIPT" record powershell evaluating official powershell
"$SCRIPT" restore --apply > "$T/results"
grep -q 'Observed: fnm' "$T/results"
grep -q 'Observed: node' "$T/results"
printf 'port fnm\nfnm install 24\nfnm default 24\n' > "$T/expected"
cmp "$T/expected" "$MOCK_LOG"
"$SCRIPT" restore --apply
cmp "$T/expected" "$MOCK_LOG"
# Do not overwrite an explicit evaluation or switch the selected manager.
if run_develop $'\n\ny\nn\n' > "$T/conflict"; then exit 1; fi
grep -q 'Existing intent conflicts' "$T/conflict"
echo 'Development profile smoke checks passed.'
