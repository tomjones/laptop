#!/usr/bin/env bash
# desc: Cockpit web console and PCP performance history
# default: no
# profiles/47-monitoring.sh — a web console for this machine, with history.
#
# Opt-in because it starts network services. Cockpit is a web console that
# signs in with your Linux account and can run commands as root, and pmproxy
# serves this machine's metrics over HTTP. Both are meant for localhost; the
# `share` command refuses to tunnel either port.
#
# shellcheck shell=bash

step "monitoring: cockpit"
if ! pkg_install cockpit cockpit-pcp cockpit-packagekit; then
  mark_fail "monitoring: cockpit" "package install failed"
elif [[ "$DRY_RUN" == "1" ]]; then
  mark_skip "monitoring: cockpit" "dry run"
elif svc_enable cockpit.socket; then
  mark_ok "monitoring: cockpit"
  note "Cockpit: https://localhost:9090, signing in with your Linux account. Its certificate is self-signed, so the browser warns once."
else
  mark_fail "monitoring: cockpit" "could not enable cockpit.socket"
fi

# PCP records the metrics behind Cockpit's history graphs. pmcd collects,
# pmlogger writes the archive, and pmproxy serves both to other tools.
step "monitoring: performance history (pcp)"
if ! pkg_install pcp; then
  mark_fail "monitoring: pcp" "package install failed"
elif [[ "$DRY_RUN" == "1" ]]; then
  mark_skip "monitoring: pcp" "dry run"
else
  _failed=0
  for _unit in pmcd pmlogger pmproxy; do
    svc_enable "$_unit" || _failed=1
  done
  if ((_failed)); then
    mark_fail "monitoring: pcp" "could not enable every service"
  else
    mark_ok "monitoring: pcp (pmcd, pmlogger, pmproxy)"
    note "pmproxy serves metrics at http://localhost:44322 for dashboards that read PCP."
  fi
  unset _failed _unit
fi
