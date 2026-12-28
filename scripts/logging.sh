#!/usr/bin/env bash

set -Eeuo pipefail

# shellcheck source=./helpers.sh
. -- "$(dirname -- "${BASH_SOURCE[0]}")/helpers.sh"

# Global (-g), so it still exists when this file is sourced inside a function.
declare -gA LOG_LEVELS=([DEBUG]=0 [INFO]=1 [WARNING]=3 [ERROR]=4)

function exit_message() {
  printf '\n %s %s %s\n\n' "${RED}>>>${RESET}" "${BOLD}${YELLOW}$1${RESET}" "${RED}⨯${RESET}" >&2
}

function __log() {
  local -r LEVEL="$1" LABEL="$2" COLOR="$3"
  # Read on each call, so a change after sourcing counts. Unset means DEBUG.
  local -r MIN_LEVEL=${LOG_LEVEL:-DEBUG}
  shift 3

  # The level is case-insensitive, and an unknown one falls back to INFO.
  if [ "${LOG_LEVELS[$LEVEL]}" -lt "${LOG_LEVELS[${MIN_LEVEL^^}]:-${LOG_LEVELS[INFO]}}" ]; then
    return 0
  fi

  local size pad_size pad line msg
  size=$(__tput cols)
  size=${size:-80}
  size=$((size < 80 ? size : 80))
  pad_size=$((size - ${#LABEL} - 3))

  # Pad with spaces, then swap them for ═ (spaces in the label stay intact).
  printf -v pad '%*s' "$((pad_size > 0 ? pad_size : 1))" ''
  printf -v line '%*s' "$size" ''

  # Get symbols from https://coolsymbol.com/
  printf ' %s ╞%s\n' "${COLOR}${BOLD}${LABEL}${RESET}" "${pad// /═}"
  for msg in "$@"; do
    echo "• $msg"
  done
  echo "${line// /═}"
}

function log_error() {
  __log "ERROR" "FAIL" "$RED" "$@" >&2
}

function log_warn() {
  __log "WARNING" "WARN" "$YELLOW" "$@" >&2
}

function log_success() {
  __log "INFO" "OK" "$GREEN" "$@"
}

function log_info() {
  local LABEL="INFO"
  local MSGS=()

  while (($#)); do
    case "$1" in
      --label)
        if (($# < 2)); then
          echo "log_info: --label needs a name" >&2
          return 2
        fi
        LABEL=${2^^}
        shift 2
        ;;
      --) # end argument parsing
        shift
        MSGS+=("$@")
        break
        ;;
      *) # preserve positional arguments, even ones that start with -
        MSGS+=("$1")
        shift
        ;;
    esac
  done

  __log "INFO" "$LABEL" "$BLUE" "${MSGS[@]}"
}

function log_debug() {
  __log "DEBUG" "DEBUG" "$MAGENTA" "$@"
}

__report_error() {
  local -r exitCode="$1"
  local trace=() i

  # Skip subshells, as the main shell reports their failure too, and `set +e`,
  # as the script goes on.
  if [ "$BASHPID" != "$$" ] || [[ $- != *e* ]]; then return 0; fi

  for ((i = 1; i < ${#BASH_SOURCE[@]}; i++)); do
    trace+=("at ${BASH_SOURCE[i]}:${BASH_LINENO[i - 1]}")
  done

  log_error "Stopped with exit code ${exitCode}" "${trace[@]}"
}

# From here on, print where the script stopped when a failing command ends it.
function report_errors() {
  trap '__report_error "$?"' ERR
}

if [ "$0" = "${BASH_SOURCE[0]}" ]; then display_version "$UTILS_VERSION"; fi
