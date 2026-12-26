#!/bin/bash
set -euo pipefail
SCRIPT="$(cd "$(dirname "$0")/.." && pwd)/laptopbuddy"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
export HOME="$T/home" LAPTOPBUDDY_HOME="$T/private" LAPTOPBUDDY_ICLOUD_ROOT="$T/cloud"
mkdir -p "$HOME" "$T/bin"
export PATH="$T/bin:$PATH" MOCK_DOWNLOADS="$T/downloads"
# Synthetic legacy material only. The executable-looking payload must stay inert.
cat > "$T/bin/curl" <<'MOCK'
#!/bin/bash
set -e
printf 'download\n' >> "$MOCK_DOWNLOADS"
while [ "$#" -gt 0 ]; do
  case "$1" in
    https://*/Microsoft.PowerShell_profile.ps1) kind=profile;;
    https://*/repoList.txt) kind=repos;;
    -o) shift; dest=$1;;
  esac
  shift
done
case "$kind" in
  profile) printf 'throw "synthetic text, do not execute"\n' > "$dest";;
  repos) printf 'https://example.invalid/synthetic/repo.git\n' > "$dest";;
esac
MOCK
chmod +x "$T/bin/curl"
"$SCRIPT" init
rc=0
"$SCRIPT" archive-windows || rc=$?
[ "$rc" = 75 ]
archive=$(find "$LAPTOPBUDDY_HOME/exports" -type d -name 'Legacy-Windows-v1-*')
[ -f "$archive/legacy-profile.ps1.txt" ] && [ -f "$archive/repositories.txt" ]
[ "$(wc -l < "$MOCK_DOWNLOADS")" = 2 ]
[ ! -e "$LAPTOPBUDDY_ICLOUD_ROOT" ]
mkdir "$LAPTOPBUDDY_ICLOUD_ROOT"
"$SCRIPT" publish
cloud="$LAPTOPBUDDY_ICLOUD_ROOT/LaptopBuddy/${archive##*/}"
cmp "$archive/repositories.txt" "$cloud/repositories.txt"
cmp "$archive/legacy-profile.ps1.txt" "$cloud/legacy-profile.ps1.txt"
"$SCRIPT" archive-windows
[ "$(wc -l < "$MOCK_DOWNLOADS")" = 2 ]
output=$("$SCRIPT" storage)
grep -q 'iCloud copy matches local archive' <<< "$output"
# Restore an archive from iCloud without GitHub access or a new download.
LAPTOPBUDDY_HOME="$T/fresh" "$SCRIPT" init
LAPTOPBUDDY_HOME="$T/fresh" "$SCRIPT" archive-windows
[ "$(wc -l < "$MOCK_DOWNLOADS")" = 2 ]
cmp "$T/fresh/exports/${archive##*/}/repositories.txt" "$cloud/repositories.txt"
# A cloud conflict cannot overwrite existing bytes.
printf 'synthetic conflict\n' >> "$cloud/repositories.txt"
rc=0
"$SCRIPT" archive-windows || rc=$?
[ "$rc" = 75 ]
grep -q 'synthetic conflict' "$cloud/repositories.txt"
! grep -q 'synthetic conflict' "$archive/repositories.txt"
echo 'Legacy archive smoke checks passed.'
