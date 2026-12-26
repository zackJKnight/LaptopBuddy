#!/bin/bash
set -euo pipefail
SCRIPT="$(cd "$(dirname "$0")/.." && pwd)/laptopbuddy"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
export HOME="$T/home" LAPTOPBUDDY_HOME="$T/private"
export MOCK_PAYLOAD="$T/payload"
mkdir -p "$HOME/.local/bin" "$T/bin"
export PATH="$T/bin:$PATH"
cp "$SCRIPT" "$HOME/.local/bin/laptopbuddy"
cat > "$T/bin/curl" <<'MOCK'
#!/bin/bash
set -e
[ "${MOCK_FAILURE:-0}" = 0 ] || exit 1
fresh=0
no_cache=0
while [ "$#" -gt 0 ]; do
  case "$1" in
    -o) shift; dest=$1;;
    "https://raw.githubusercontent.com/"*"fresh="*) fresh=1;;
    "Cache-Control: no-cache") no_cache=1;;
  esac
  shift
done
[ "$fresh" = 1 ] && [ "$no_cache" = 1 ]
cp "$MOCK_PAYLOAD" "$dest"
MOCK
chmod +x "$T/bin/curl"
# A downloaded script must not run during update.
printf '#!/bin/bash\nVERSION=9.9.9\nexit 42\n' > "$MOCK_PAYLOAD"
"$SCRIPT" update
cmp "$MOCK_PAYLOAD" "$HOME/.local/bin/laptopbuddy"
output=$("$SCRIPT" update)
grep -q 'Downloaded version 9.9.9 matches' <<< "$output"
cp "$HOME/.local/bin/laptopbuddy" "$T/saved"
printf 'not a script\n' > "$MOCK_PAYLOAD"
! "$SCRIPT" update
cmp "$T/saved" "$HOME/.local/bin/laptopbuddy"
! MOCK_FAILURE=1 "$SCRIPT" update
cmp "$T/saved" "$HOME/.local/bin/laptopbuddy"
[ ! -e "$LAPTOPBUDDY_HOME" ]
echo 'Update smoke checks passed.'
