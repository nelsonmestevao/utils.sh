#!/usr/bin/env bash

set -Eeuo pipefail

# shellcheck source=./logging.sh
. -- "$(dirname -- "${BASH_SOURCE[0]}")/logging.sh"

__usage_error() {
  exit_message "$1, see ${PROGRAM:-$(basename "$0")} --help"
  exit 1
}

# Does the work of `parse_args`, except for the help and the version, which it
# leaves in __ARGS_ACTION.
__read_args() {
  local -A names=() takes_value=()
  local required=() max=0 unlimited=0
  local opt name value i

  # Global (-g), as they are for the script that calls this.
  declare -gA OPTIONS=()
  declare -ga ARGS=()
  __ARGS_ACTION=""

  while [ "${1:?"parse_args needs -- before the script's arguments"}" != "--" ]; do
    case "$1" in
      -*)
        opt=${1%=}
        name=${opt#*/}
        name=${name#-}
        name=${name#-}
        names[${opt%%/*}]=$name
        names[${opt#*/}]=$name
        OPTIONS[$name]=""
        if [[ "$1" == *= ]]; then takes_value[$name]=1; fi
        ;;
      '<'* | '['*)
        if [[ "$1" == '<'* ]]; then required+=("$1"); fi
        if [[ "$1" == *...? ]]; then unlimited=1; fi
        max=$((max + 1))
        ;;
      *)
        echo "parse_args does not know '$1'" >&2
        exit 1
        ;;
    esac
    shift
  done
  shift

  while (($#)); do
    case "$1" in
      --)
        shift
        ARGS+=("$@")
        break
        ;;
      -?*)
        # The name without the value, for options like --output=file
        opt=${1%%=*}
        name=${names[$opt]:-}
        value=1

        if [ -z "$name" ]; then
          case "$opt" in
            -h | --help) __ARGS_ACTION=help ;;
            -v | --version) __ARGS_ACTION=version ;;
            *) __usage_error "Unknown option '$opt'" ;;
          esac
          return 0
        fi

        if [[ "$1" == *=* ]]; then
          if [ -z "${takes_value[$name]:-}" ]; then __usage_error "Option '$opt' takes no value"; fi
          value=${1#*=}
        elif [ -n "${takes_value[$name]:-}" ]; then
          if (($# < 2)); then __usage_error "Option '$opt' needs a value"; fi
          value=$2
          shift
        fi

        # shellcheck disable=SC2034 # the script that calls this reads it
        OPTIONS[$name]=$value
        ;;
      *) ARGS+=("$1") ;;
    esac
    shift
  done

  # An empty argument is most often an unset variable, so it counts as missing.
  for ((i = 0; i < ${#required[@]}; i++)); do
    if [ -z "${ARGS[i]:-}" ]; then __usage_error "Missing ${required[i]}"; fi
  done

  if ((unlimited == 0 && ${#ARGS[@]} > max)); then
    __usage_error "Unexpected argument '${ARGS[max]}'"
  fi
}

# Read a script's options into OPTIONS, and its other arguments into ARGS.
# Usage: parse_args [SPEC...] -- "$@"
#
# Each SPEC is one of:
#   -p/--plain       A flag. OPTIONS[plain] is 1 when it was given, or empty.
#   -o/--output=     An option with a value, in OPTIONS[output].
#   '<file>'         An argument the script needs. '<file...>' takes many.
#   '[file]'         An argument it can do without. '[file...]' takes many.
#
# -h/--help calls the script's display_help, and -v/--version prints VERSION.
function parse_args() {
  __read_args "$@"

  # Done here, where display_help can't see the local variables of __read_args.
  case "$__ARGS_ACTION" in
    help)
      display_help
      exit 0
      ;;
    version)
      display_version "${VERSION:-}" "${PROGRAM:-$(basename "$0")}"
      exit 0
      ;;
  esac
}

if [ "$0" = "${BASH_SOURCE[0]}" ]; then display_version "$UTILS_VERSION"; fi
