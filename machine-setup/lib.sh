#!/usr/bin/env bash
# Shared status output. Source this; do not execute it.

if [[ -t 1 && -z "${NO_COLOR:-}" ]]; then
  C_RESET=$'\033[0m'
  C_GREEN=$'\033[32m'
  C_RED=$'\033[31m'
  C_DIM=$'\033[2m'
  C_BOLD=$'\033[1m'
else
  C_RESET='' C_GREEN='' C_RED='' C_DIM='' C_BOLD=''
fi

CLEAR_LINE=$'\r\033[2K'

ok()   { printf '%s%s✓%s %s\n' "$CLEAR_LINE" "$C_GREEN" "$C_RESET" "$1"; }
fail() { printf '%s%s✗%s %s\n' "$CLEAR_LINE" "$C_RED" "$C_RESET" "$1"; }
note() { printf '%s%s%s\n' "$C_DIM" "$1" "$C_RESET"; }

# Failures from this script and any setup script it runs go into one file, so
# the script that started the run can list them all at the end. The first
# script to source this file creates it; child scripts inherit it.
if [[ -z "${SETUP_FAILURES:-}" ]]; then
  SETUP_FAILURES="$(mktemp)"
  export SETUP_FAILURES
  SETUP_FAILURES_OWNER=$$
fi

record_failure() { printf '%s\n' "$1" >>"$SETUP_FAILURES"; }

# run_quiet "Label" cmd...
# Runs cmd silently and prints a green check or a red cross. On failure it
# prints everything cmd wrote, indented, and returns cmd's exit code.
run_quiet() {
  local label="$1"; shift
  local log code=0
  log="$(mktemp)"

  printf '%s%s·%s %s' "$CLEAR_LINE" "$C_DIM" "$C_RESET" "$label"

  "$@" >"$log" 2>&1 || code=$?
  if [[ "$code" -eq 0 ]]; then
    ok "$label"
  else
    # A child that read a password (sudo) can leave the tty without newline
    # translation, which prints the error dump as a staircase.
    if [[ -t 1 ]]; then stty sane 2>/dev/null || true; fi
    fail "$label (exit $code)"
    sed 's/^/    /' "$log" >&2
  fi
  rm -f "$log"
  return "$code"
}

# step "Label" cmd...
# A failure is recorded and the run moves on to the next step. A locked-down
# machine (proxy, certificate inspection, no admin rights) can refuse any one
# package, and that should not stop the rest of the setup.
step() {
  run_quiet "$@" || record_failure "$1"
  return 0
}

# required_step "Label" cmd...
# For the few things every later step depends on. A failure stops the run.
required_step() {
  local code=0
  run_quiet "$@" || code=$?
  if [[ "$code" -ne 0 ]]; then
    record_failure "$1"
    report_failures || true
    exit "$code"
  fi
}

# run_script "Label" path [args...]
# Runs another setup script with its output shown. Its own failed steps are
# already recorded; this records only a crash that stopped it early.
run_script() {
  local label="$1"; shift
  "$@" || record_failure "$label (stopped early)"
  return 0
}

# report_failures
# In the script that started the run, lists every failed step and exits 1 if
# there were any. In a child script it does nothing, so the list prints once.
report_failures() {
  [[ "${SETUP_FAILURES_OWNER:-}" == "$$" ]] || return 0
  local code=0
  if [[ -s "$SETUP_FAILURES" ]]; then
    echo
    printf '%s%sThese steps did not complete:%s\n' "$C_RED" "$C_BOLD" "$C_RESET"
    sed 's/^/  - /' "$SETUP_FAILURES"
    note "Everything else ran. Fix or skip these, then rerun; finished steps are skipped."
    code=1
  fi
  rm -f "$SETUP_FAILURES"
  return "$code"
}

# version "Label" cmd...
# Prints a green check with the tool's version, or a red cross if it is missing.
version() {
  local label="$1"; shift
  local out
  if out="$("$@" 2>/dev/null | head -1)"; then
    ok "$label $C_DIM$out$C_RESET"
  else
    fail "$label $C_DIM not found$C_RESET"
  fi
}
