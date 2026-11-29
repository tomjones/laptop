#!/usr/bin/env bash
# Tests for setup.sh, its library, capture.sh and the bundled commands.
#
# Usage: tests/run.sh
#
# Everything runs in dry-run or verify mode against a temporary home directory,
# so nothing is installed and your own files are never read or written.

set -uo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf -- "${TMP:?}"' EXIT

PASS=0
FAIL=0
check() { # name, command...
  local name="$1"; shift
  if "$@" >/dev/null 2>&1; then
    PASS=$((PASS + 1))
  else
    FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$name"
  fi
}
contains() { [[ "$1" == *"$2"* ]]; }
plain() { sed 's/\x1b\[[0-9;]*m//g'; }

# ----- every script parses -----------------------------------------------------

for f in "$REPO"/*.sh "$REPO"/lib/*.sh "$REPO"/profiles/*.sh "$REPO"/files/bin/* "$REPO"/tests/*.sh; do
  check "syntax: ${f#"$REPO"/}" bash -n "$f"
done

# ----- profiles ----------------------------------------------------------------

PROFILES=()
for f in "$REPO"/profiles/[0-9][0-9]-*.sh; do
  name="$(basename "$f" .sh)"; name="${name#*-}"
  PROFILES+=("$name")
  check "profile $name: has a description" grep -q '^# desc: .' "$f"
done
check "profiles: numeric prefixes are unique" \
  test "$(find "$REPO/profiles" -name '[0-9][0-9]-*.sh' -printf '%f\n' | cut -c1-2 | sort | uniq -d | wc -l)" -eq 0

LIST="$("$REPO/setup.sh" --list 2>&1 | plain)"
check "setup --list: exits 0" "$REPO/setup.sh" --list
for name in "${PROFILES[@]}"; do
  check "setup --list: shows $name" contains "$LIST" "  $name "
done
check "setup --list: marks opt-in profiles" contains "$LIST" "(opt-in)"

# ----- arguments ---------------------------------------------------------------

check "setup: no arguments prints usage and exits 0" "$REPO/setup.sh"
check "setup: rejects an unknown option" bash -c "! '$REPO/setup.sh' --nope"
check "setup: rejects an unknown profile" bash -c "! '$REPO/setup.sh' no-such-profile"

# ----- dry run changes nothing -------------------------------------------------

DRY_HOME="$TMP/home-dry"; mkdir -p "$DRY_HOME"
# USER is unset here because containers and some root shells start without it.
DRY="$(env -u USER HOME="$DRY_HOME" "$REPO/setup.sh" --all monitoring optional --dry-run --no-log 2>&1 | plain)"
DRY_STATUS="${PIPESTATUS[0]}"
check "dry run: exits 0" test "$DRY_STATUS" -eq 0
check "dry run: creates nothing in the home directory" test -z "$(find "$DRY_HOME" -mindepth 1 -print -quit)"
check "dry run: says so" contains "$DRY" "dry run — nothing will be changed"
check "dry run: reports no failed step" contains "$DRY" " 0 failed"
# When a step does fail, say which: the run's output is otherwise only in a variable.
contains "$DRY" " 0 failed" || printf '%s\n' "$DRY" | grep -E '^ +XX |unbound variable|: line [0-9]+:' | sed 's/^/     /'
for name in "${PROFILES[@]}"; do
  check "dry run: runs $name" contains "$DRY" "[$name] "
done

# ----- --all leaves opt-in profiles out unless they are named --------------------

ALL="$(HOME="$DRY_HOME" "$REPO/setup.sh" --all --dry-run --no-log 2>&1 | plain | grep '^  profiles:')"
check "--all: includes core" contains "$ALL" " core "
check "--all: leaves monitoring out" bash -c "[[ \"\$1\" != *monitoring* ]]" _ "$ALL"
check "--all: leaves optional out" bash -c "[[ \"\$1\" != *optional* ]]" _ "$ALL"
NAMED="$(HOME="$DRY_HOME" "$REPO/setup.sh" --all monitoring --dry-run --no-log 2>&1 | plain | grep '^  profiles:')"
check "--all monitoring: adds the named opt-in profile" contains "$NAMED" "monitoring"
check "--all monitoring: keeps the defaults" contains "$NAMED" " core "
ORDER="$(HOME="$DRY_HOME" "$REPO/setup.sh" wsl core --dry-run --no-log 2>&1 | plain | grep '^  profiles:')"
check "profiles run in their own order whatever order they are named in" contains "$ORDER" "core wsl"

# ----- what a run installs is visible to the next step ---------------------------

SEEN_HOME="$TMP/home-seen"; mkdir -p "$SEEN_HOME/.local/bin"
printf '#!/bin/sh\n' > "$SEEN_HOME/.local/bin/yq"; chmod +x "$SEEN_HOME/.local/bin/yq"
SEEN="$(HOME="$SEEN_HOME" PATH="/usr/local/bin:/usr/bin:/bin" "$REPO/setup.sh" core --verify --no-log 2>&1 | plain)"
check "setup: finds a tool in ~/.local/bin when PATH does not include it yet" contains "$SEEN" "yq (already installed)"

# ----- the run log -------------------------------------------------------------

LOG_HOME="$TMP/home-log"; mkdir -p "$LOG_HOME"
HOME="$LOG_HOME" XDG_STATE_HOME="$LOG_HOME/state" "$REPO/setup.sh" shell --dry-run >/dev/null 2>&1
check "log: a run writes a log file" test -n "$(find "$LOG_HOME/state/laptop" -name 'setup-*.log' -size +0 2>/dev/null)"

# ----- verify installs nothing -------------------------------------------------

VERIFY_HOME="$TMP/home-verify"; mkdir -p "$VERIFY_HOME"
VERIFY="$(env -u USER HOME="$VERIFY_HOME" "$REPO/setup.sh" --verify --all --no-log 2>&1 | plain)"
check "verify: creates nothing in the home directory" test -z "$(find "$VERIFY_HOME" -mindepth 1 -print -quit)"
check "verify: says so" contains "$VERIFY" "nothing will be installed"
check "verify: ends with a summary" contains "$VERIFY" "Summary"

# ----- lib/common.sh -----------------------------------------------------------

lib() { # shell snippet run with the library loaded and color off
  NO_COLOR=1 bash -c ". '$REPO/lib/common.sh'; $1" _ "${@:2}"
}

F="$TMP/lines"
lib 'ensure_line "$1" "alpha"; ensure_line "$1" "alpha"; ensure_line "$1" "beta"' "$F"
check "ensure_line: appends a line once" test "$(cat "$F")" = "alpha
beta"
check "ensure_line: reports an existing line" bash -c "! NO_COLOR=1 bash -c \". '$REPO/lib/common.sh'; ensure_line '$F' alpha\""

B="$TMP/block"
printf 'mine\n' > "$B"
printf 'one\n' | lib 'ensure_block "$1" test' "$B"
check "ensure_block: keeps what was already in the file" grep -qx 'mine' "$B"
check "ensure_block: writes the block between markers" bash -c "grep -q '^# >>> test >>>$' '$B' && grep -qx 'one' '$B' && grep -q '^# <<< test <<<$' '$B'"
SIZE="$(wc -c < "$B")"
printf 'one\n' | lib 'ensure_block "$1" test' "$B"
check "ensure_block: an unchanged block leaves the file alone" test "$(wc -c < "$B")" -eq "$SIZE"
printf 'two\n' | lib 'ensure_block "$1" test' "$B"
check "ensure_block: a changed block replaces the old one" bash -c "grep -qx 'two' '$B' && ! grep -qx 'one' '$B'"
check "ensure_block: replacing does not duplicate the markers" test "$(grep -c '>>> test >>>' "$B")" -eq 1
for _ in 1 2 3; do printf 'two\n' | lib 'ensure_block "$1" test' "$B"; done
check "ensure_block: repeated runs do not grow the file" test "$(grep -c '' "$B")" -le 6

D="$TMP/dry-target"
DRY_RUN=1 lib 'run touch "$1"; run_sh "touch $1"; printf x | ensure_block "$1" t; ensure_line "$1" x' "$D" >/dev/null
check "dry run: run, run_sh, ensure_block and ensure_line write nothing" test ! -e "$D"

check "want: an installed command needs no install" lib 'want bash'
check "want: a missing command needs an install" bash -c "! NO_COLOR=1 bash -c \". '$REPO/lib/common.sh'; want no-such-command-zz\""
MISSING="$(VERIFY_ONLY=1 lib 'want no-such-command-zz; printf "%s" "${STEPS_FAIL[*]}"' 2>/dev/null)"
check "want: verify mode reports a missing command and installs nothing" contains "$MISSING" "no-such-command-zz"

# The release lookup falls back to the release page when the API gives nothing.
mkdir -p "$TMP/curl-bin"
cat > "$TMP/curl-bin/curl" <<'EOF'
#!/bin/sh
case "$*" in
  *api.github.com*) exit 22 ;;
  *releases/latest*) printf 'HTTP/2 302\r\nlocation: https://github.com/example/tool/releases/tag/v1.2.3\r\n\r\n' ;;
esac
EOF
chmod +x "$TMP/curl-bin/curl"
TAG="$(PATH="$TMP/curl-bin:$PATH" lib 'github_latest_tag example/tool')"
check "github_latest_tag: falls back to the release page" test "$TAG" = "v1.2.3"

# ----- lib/distro.sh -----------------------------------------------------------

map() { NO_COLOR=1 bash -c ". '$REPO/lib/common.sh'; . '$REPO/lib/distro.sh'; PKG_FAMILY=$1; pkg_map $2"; }
check "pkg_map: Debian names pass through" test "$(map debian libpq-dev)" = "libpq-dev"
check "pkg_map: Fedora name" test "$(map rhel libpq-dev)" = "libpq-devel"
check "pkg_map: Arch name" test "$(map arch libpq-dev)" = "postgresql-libs"
check "pkg_map: one name can become several packages" test "$(map rhel build-essential)" = "gcc gcc-c++ make"
check "pkg_map: a package with no equivalent is marked" test "$(map arch postgresql-contrib)" = "-"
check "pkg_map: an unknown family has no packages" test "$(map other curl)" = "-"

# ----- pending-updates -----------------------------------------------------------

mkdir -p "$TMP/bin"
cat > "$TMP/bin/apt" <<'EOF'
#!/bin/sh
echo "Listing..."
[ -n "$FAKE_UPDATES" ] && printf '%b' "$FAKE_UPDATES"
exit 0
EOF
chmod +x "$TMP/bin/apt"
updates() { # fake apt output -> what pending-updates prints
  rm -rf "$TMP/cache"
  FAKE_UPDATES="$1" XDG_CACHE_HOME="$TMP/cache" PATH="$TMP/bin:$PATH" "$REPO/files/bin/pending-updates"
}
check "pending-updates: none" test "$(updates '')" = "none"
check "pending-updates: counts updates" test "$(updates 'a/stable 2 amd64 [upgradable from: 1]\nb/stable 2 amd64 [upgradable from: 1]\n')" = "2"
check "pending-updates: counts security updates" \
  test "$(updates 'a/stable-security 2 amd64 [upgradable from: 1]\nb/stable 2 amd64 [upgradable from: 1]\n')" = "2 (1 security)"
check "pending-updates: writes its cache" test -s "$TMP/cache/pending-updates"

# ----- share ---------------------------------------------------------------------

check "share --help: exits 0" "$REPO/files/bin/share" --help
REFUSED="$("$REPO/files/bin/share" 5432 2>&1)"
check "share: refuses a database port" bash -c "! '$REPO/files/bin/share' 5432"
check "share: says why" contains "$REFUSED" "never expose a database"
check "share: refuses the Cockpit port" bash -c "! '$REPO/files/bin/share' 9090"
check "share: rejects something that is not a port" bash -c "! '$REPO/files/bin/share' not-a-port"

# ----- capture.sh ------------------------------------------------------------------

CAP_HOME="$TMP/home-capture"; mkdir -p "$CAP_HOME"
check "capture: exits 0" env HOME="$CAP_HOME" MANIFEST_DIR="$TMP/manifests" "$REPO/capture.sh"
for f in node.txt python.txt local-binaries.txt system-tuning.txt repos.txt; do
  check "capture: writes $f" test -s "$TMP/manifests/$f"
done

# ----- files the profiles install exist --------------------------------------------

for f in files/inputrc files/bin/secrets files/bin/share files/bin/pending-updates files/fastfetch/config.jsonc \
         files/sysctl/91-wsl-hvsock-buffers.conf files/wslconfig.example; do
  check "payload: $f exists" test -s "$REPO/$f"
done
while IFS= read -r ref; do
  check "payload: profiles reference an existing file ($ref)" test -e "$REPO/$ref"
done < <(grep -ho '\${LAPTOP_DIR}/files/[A-Za-z0-9._/-]*' "$REPO"/profiles/*.sh | sed 's#\${LAPTOP_DIR}/##; s#\.$##' | sort -u | grep -v '^files/claude$')

# ----- result ----------------------------------------------------------------------

printf '%d passed, %d failed\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
