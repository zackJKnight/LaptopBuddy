#!/bin/bash
set -euo pipefail
SCRIPT="$(cd "$(dirname "$0")/.." && pwd)/laptopbuddy"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
export HOME="$T/home" LAPTOPBUDDY_HOME="$T/private" LAPTOPBUDDY_ICLOUD_ROOT="$T/cloud"
export MOCK_DEV_DIR="$T/dev" MOCK_SWIFT="$T/bin/swift" MOCK_PROBE_CALLS="$T/probes"
mkdir -p "$HOME" "$T/cloud" "$T/bin" "$T/dev/usr/bin"
export PATH="$T/bin:$PATH"
cat > "$T/bin/xcode-select" <<'MOCK'
#!/bin/bash
[ "$1" = -p ] && printf '%s\n' "$MOCK_DEV_DIR"
MOCK
cat > "$T/dev/usr/bin/git" <<'MOCK'
#!/bin/bash
printf 'git version synthetic\n'
MOCK
cat > "$T/bin/xcrun" <<'MOCK'
#!/bin/bash
[ "$*" = '--find swift' ] && printf '%s\n' "$MOCK_SWIFT"
MOCK
cat > "$T/bin/swift" <<'MOCK'
#!/bin/bash
set -e
[ -f "$1" ]
grep -q 'ubiquitousItemIsUploadedKey' "$1"
shift
[ "$#" -ge 2 ]
for file in "$@"; do
  [ -f "$file" ]
  printf '%s\n' "${file##*/}" >> "$MOCK_PROBE_CALLS"
done
[ "${MOCK_RESULT:-unknown}" != fail ] || exit 1
printf '%s\n' "${MOCK_RESULT:-unknown}"
MOCK
chmod +x "$T/bin/"* "$T/dev/usr/bin/git"
"$SCRIPT" bootstrap
output=$(MOCK_RESULT=uploaded "$SCRIPT" storage)
grep -q 'Latest approved snapshot: Apple reports all files uploaded' <<< "$output"
for name in permanent.tsv zsh.zsh manifest.sha256; do grep -q "^$name$" "$MOCK_PROBE_CALLS"; done
output=$(MOCK_RESULT=pending "$SCRIPT" storage)
grep -q 'Apple reports upload pending' <<< "$output"
output=$(MOCK_RESULT=problem "$SCRIPT" storage)
grep -q 'Apple reports an upload error' <<< "$output"
for result in unknown fail unexpected; do
  output=$(MOCK_RESULT="$result" "$SCRIPT" storage)
  grep -q 'Apple upload status unknown' <<< "$output"
  ! grep -q 'Apple reports all files uploaded' <<< "$output"
done
# A locally conflicting cloud copy must never be treated as uploaded.
snapshot=$(cat "$LAPTOPBUDDY_HOME/storage/latest-snapshot")
printf 'synthetic conflict\n' > "$LAPTOPBUDDY_ICLOUD_ROOT/LaptopBuddy/$snapshot/permanent.tsv"
before=$(wc -l < "$MOCK_PROBE_CALLS")
output=$(MOCK_RESULT=uploaded "$SCRIPT" storage)
grep -q 'unavailable/conflicting' <<< "$output"
[ "$before" = "$(wc -l < "$MOCK_PROBE_CALLS")" ]
echo 'iCloud metadata status smoke checks passed (native reader mocked).'
