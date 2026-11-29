#!/usr/bin/env bash
# desc: earlyoom, sysstat, everyday utilities, and the terminal banner
# profiles/45-system.sh — machine health and the login banner.
# shellcheck shell=bash

step "system: utilities"
if pkg_install p7zip-full speedtest-cli python3-requests; then
  mark_ok
else
  mark_fail "" "package install failed"
fi

# When memory runs out, the kernel's own OOM killer acts late: the machine
# first stalls for minutes while it swaps. earlyoom ends the largest process
# sooner, at 10% free memory and 20% free swap, and reports once an hour.
# Under WSL the memory ceiling is whatever .wslconfig sets, so a large build
# reaches it more easily than on bare metal.
step "system: earlyoom"
EARLYOOM_ARGS="${EARLYOOM_ARGS:--m 10 -s 20 -r 3600}"
if ! pkg_install earlyoom; then
  mark_fail "system: earlyoom" "package install failed"
elif [[ "$DRY_RUN" == "1" ]]; then
  skip "would set EARLYOOM_ARGS=\"${EARLYOOM_ARGS}\" in /etc/default/earlyoom"
  mark_skip "system: earlyoom" "dry run"
else
  if ! grep -qsxF "EARLYOOM_ARGS=\"${EARLYOOM_ARGS}\"" /etc/default/earlyoom; then
    backup_once /etc/default/earlyoom
    printf 'EARLYOOM_ARGS="%s"\n' "$EARLYOOM_ARGS" | as_root tee /etc/default/earlyoom >/dev/null
  fi
  if svc_enable earlyoom; then
    mark_ok "system: earlyoom (${EARLYOOM_ARGS})"
  else
    mark_fail "system: earlyoom" "could not enable the service"
  fi
fi

# sysstat keeps a history of CPU, memory, disk and network activity that `sar`
# reads back, which answers "what was the machine doing at 3 pm" after the fact.
step "system: sysstat"
if ! pkg_install sysstat; then
  mark_fail "system: sysstat" "package install failed"
elif [[ "$DRY_RUN" == "1" ]]; then
  mark_skip "system: sysstat" "dry run"
elif svc_enable sysstat; then
  mark_ok "system: sysstat"
else
  mark_fail "system: sysstat" "could not enable the service"
fi

# --------------------------------------------------------------- banner ----

# fastfetch is in Debian 13 and Ubuntu 24.10 onward. On older releases the
# package step fails and the project's own .deb is installed.
step "system: fastfetch"
if want fastfetch; then :; else
  if pkg_install fastfetch 2>/dev/null; then
    mark_ok "system: fastfetch"
  elif [[ "$PKG_FAMILY" == "debian" ]]; then
    _tag="$(github_latest_tag fastfetch-cli/fastfetch)"; _tag="${_tag:-2.68.1}"
    _arch="$(arch_go)"; [[ "$_arch" == "arm64" ]] && _arch="aarch64"
    if fetch "https://github.com/fastfetch-cli/fastfetch/releases/download/${_tag}/fastfetch-linux-${_arch}.deb" /tmp/fastfetch.deb \
       && as_root dpkg -i /tmp/fastfetch.deb
    then mark_ok "system: fastfetch ${_tag}"; else mark_fail "system: fastfetch"; fi
    run rm -f /tmp/fastfetch.deb; unset _tag _arch
  else
    mark_fail "system: fastfetch" "package install failed"
  fi
fi

# Counts pending apt updates for the banner, cached so a new terminal does not
# wait on apt.
step "system: pending-updates command"
if [[ "$PKG_FAMILY" != "debian" ]]; then
  mark_skip "system: pending-updates command" "counts apt updates, so Debian and Ubuntu only"
elif cmp -s "${LAPTOP_DIR}/files/bin/pending-updates" "$HOME/.local/bin/pending-updates"; then
  mark_skip "system: pending-updates command" "already current"
elif run mkdir -p "$HOME/.local/bin" \
     && run install -m 0755 "${LAPTOP_DIR}/files/bin/pending-updates" "$HOME/.local/bin/pending-updates"; then
  mark_ok "system: pending-updates command"
else
  mark_fail "system: pending-updates command"
fi

step "system: fastfetch config"
if [[ -f "$HOME/.config/fastfetch/config.jsonc" ]]; then
  mark_skip "system: fastfetch config" "exists — not overwriting"
elif run mkdir -p "$HOME/.config/fastfetch" \
     && run cp "${LAPTOP_DIR}/files/fastfetch/config.jsonc" "$HOME/.config/fastfetch/config.jsonc"; then
  mark_ok "system: fastfetch config"
else
  mark_fail "system: fastfetch config"
fi

# The banner gets its own managed block so it can be removed without touching
# the main one. A ~/.bashrc that already runs fastfetch is left as it is, or
# every new terminal would print the banner twice.
step "system: terminal banner"
_outside=0
if [[ -f "$HOME/.bashrc" ]]; then
  _outside="$(awk -v b='# >>> laptop banner >>>' -v e='# <<< laptop banner <<<' \
    'index($0,b){f=1} !f{print} index($0,e){f=0}' "$HOME/.bashrc" | grep -c 'fastfetch' || true)"
fi
if ((_outside > 0)); then
  mark_skip "system: terminal banner" "~/.bashrc already runs fastfetch"
elif [[ "$DRY_RUN" == "1" ]]; then
  skip "would manage the 'laptop banner' block in ~/.bashrc"
  mark_skip "system: terminal banner" "dry run"
elif ensure_block "$HOME/.bashrc" "laptop banner" <<'BLOCK'
# One banner per terminal: skipped in nested shells and when output is not a
# terminal.
if [ -t 1 ] && [ "${SHLVL:-1}" -le 1 ] && command -v fastfetch >/dev/null 2>&1; then
  fastfetch
fi
BLOCK
then
  mark_ok "system: terminal banner"
else
  mark_skip "system: terminal banner" "already current"
fi
unset _outside
