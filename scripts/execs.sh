#!/usr/bin/env bash

set -Eeuo pipefail

# shellcheck source=./helpers.sh
. -- "$(dirname -- "${BASH_SOURCE[0]}")/helpers.sh"

# Add a command to a signal's trap, keeping the commands already there.
__set_trap() {
  local -r signal="$1" cmd="$2" order="${3:-last}" newline=$'\n'
  local current=""

  # In a subshell Bash shows the parent's traps until the first trap change.
  # Reset KILL, which cannot have a handler, to see only this shell's traps.
  if [ "$BASHPID" != "$$" ]; then trap - KILL; fi
  # `trap -p` prints `trap -- 'commands' SIGNAL`, so the commands end up in $3.
  eval "set -- $(trap -p "$signal")"
  current="${3:-}"
  # In POSIX mode an unset trap prints as `trap -- - EXIT`.
  if [ "$current" = - ]; then current=""; fi

  if [[ "$newline$current$newline" == *"$newline$cmd$newline"* ]]; then return 0; fi

  # A newline also works after a comment or `&`.
  if [ "$order" = first ]; then
    current="$cmd${current:+$newline$current}"
  else
    current="${current:+$current$newline}$cmd"
  fi
  # shellcheck disable=SC2064 # expand the commands now, on purpose
  trap -- "$current" "$signal"
}

# Run a command when the script ends, even on an error or when killed. One that
# fails doesn't stop the others or change the exit code.
# Usage: on_exit CMD [ARGS...]
function on_exit() {
  local cmd
  printf -v cmd '%q ' "$@"
  __set_trap EXIT "$cmd|| true"
}

# Runs on exit, in case the script ends in the middle of `execute`: ends the
# jobs still running and removes the file with their output.
__execute_cleanup() {
  local pid IFS=$'\n'

  # A signal can run the caller's EXIT trap while wait still hides stderr.
  if [ -n "${__execute_stderr:-}" ]; then
    exec 2>&"$__execute_stderr" {__execute_stderr}>&-
  fi

  # Jobs may end on their own meanwhile, and their exit codes must not
  # replace the script's own exit code.
  for pid in $(jobs -p); do
    kill "$pid" &>/dev/null || true
    wait "$pid" &>/dev/null || true
  done

  if [ -n "${__EXECUTE_OUTPUT:-}" ]; then
    rm -f -- "$__EXECUTE_OUTPUT"
  fi
  return "${1:-0}"
}

__print_error_stream() {
  local line

  # `|| [ -n "$line" ]` keeps a last line that has no trailing newline.
  while IFS= read -r line || [ -n "$line" ]; do
    printf '    ↳ %s: %s\n' "${RED}ERROR${RESET}" "$line"
  done
}

__print_result() {
  if [ "$1" -eq 0 ]; then
    printf ' • %s %s\n' "$2" "${GREEN}✓${RESET}"
  else
    printf ' • %s %s\n' "$2" "${RED}⨯${RESET}"
  fi
}

# Ideas from https://github.com/alrra/dotfiles/blob/main/src/os/utils.sh
__show_spinner() {
  local -r PID="$1" MSG="$2"
  # An array, as slicing a string would cut these multibyte characters in the
  # C locale (cron, Docker).
  local -ra FRAMES=(⡿ ⣟ ⣯ ⣷ ⣾ ⣽ ⣻ ⢿)
  local -r RESTORE_CURSOR=$(__tput rc)
  local i=0

  # Make room below, so the text doesn't reach the bottom line of the
  # terminal: the saved cursor position doesn't follow the scrolling.
  # See also: https://unix.stackexchange.com/a/278888
  printf '\n\n\n'
  __tput cuu 3
  __tput sc

  while kill -0 "$PID" &>/dev/null; do
    printf ' • %s %s\n' "$MSG" "${FRAMES[i++ % ${#FRAMES[@]}]}"
    sleep 0.2
    printf '%s' "$RESTORE_CURSOR"
  done
}

function execute() {
  # Global, so the cleanup on exit can find it.
  __EXECUTE_OUTPUT="$(mktemp)" || return
  # Run before a trap that may call exit. Keep $? for that trap under set -e.
  __set_trap EXIT '__execute_cleanup "$?" && :' first

  # Start the command before any locals can hide the caller's variables.
  eval -- "$1" &>"$__EXECUTE_OUTPUT" &
  local -r cmdsPID=$!
  local exitCode

  # Animate only on a terminal that can save the cursor position (not
  # TERM=dumb or unset). Logs and pipes get just the result line.
  if [ -t 1 ] && [ -n "$(__tput sc)" ]; then
    __show_spinner "$cmdsPID" "${2:-$1}"
  fi

  # Hide Bash's job diagnostic if the command dies from a signal.
  local __execute_stderr
  exec {__execute_stderr}>&2 || __execute_stderr=""
  while true; do
    exitCode=0
    wait "$cmdsPID" 2>/dev/null || exitCode=$?
    # A caught signal interrupts wait but leaves the command in the job list.
    if ((exitCode <= 128)) || ! jobs -p | grep -Fxq "$cmdsPID"; then break; fi
  done
  if [ -n "$__execute_stderr" ]; then
    exec {__execute_stderr}>&-
    __execute_stderr=""
  fi

  __print_result "$exitCode" "${2:-$1}"

  if [ "$exitCode" -ne 0 ]; then
    __print_error_stream <"$__EXECUTE_OUTPUT"
  fi

  rm -f -- "$__EXECUTE_OUTPUT"
  __EXECUTE_OUTPUT=""

  return "$exitCode"
}

if [ "$0" = "${BASH_SOURCE[0]}" ]; then display_version "$UTILS_VERSION"; fi
