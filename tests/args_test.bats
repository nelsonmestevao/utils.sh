#!/usr/bin/env bats

# For `run --separate-stderr`
bats_require_minimum_version 1.5.0

load ../scripts/args.sh

PROGRAM=tool
VERSION=1.2.3

display_help() {
  echo "help text"
}

# Run parse_args with the specs before `--`, then print what it read
parse() {
  parse_args "$@"
  echo "parsed"
  local name
  for name in $(printf '%s\n' "${!OPTIONS[@]}" | sort); do
    echo "${name}=[${OPTIONS[$name]}]"
  done
  if ((${#ARGS[@]})); then printf 'arg [%s]\n' "${ARGS[@]}"; fi
}

assert_usage_error() {
  [ "$status" -eq 1 ]
  [ -z "$output" ]
  # All of stderr, so an error from bash itself does not go unseen. `run`
  # drops the white space at the start.
  local -r expected=$(exit_message "$1, see tool --help" 2>&1)
  [ "$stderr" = "${expected#$'\n '}" ]
}

@test "parse_args reads flags by their short and long names" {
  local flag
  for flag in -p --plain; do
    run parse -p/--plain -q/--quiet -- "$flag"

    [ "$status" -eq 0 ]
    [ "$output" = $'parsed\nplain=[1]\nquiet=[]' ]
  done
}

@test "parse_args reads flags with only one name" {
  run parse --dry-run -x -- -x --dry-run

  [ "$status" -eq 0 ]
  [ "$output" = $'parsed\ndry-run=[1]\nx=[1]' ]
}

@test "parse_args reads option values, after a space or an equals sign" {
  run parse -o/--output= -- -o "a  b"
  [ "$output" = $'parsed\noutput=[a  b]' ]

  run parse -o/--output= -- --output -dash
  [ "$output" = $'parsed\noutput=[-dash]' ]

  run parse -o/--output= -- --output=k=v
  [ "$output" = $'parsed\noutput=[k=v]' ]
}

@test "parse_args keeps the last value of a repeated option" {
  run parse -o/--output= -- -o one -o two

  [ "$output" = $'parsed\noutput=[two]' ]
}

@test "parse_args takes options before and after the arguments" {
  run parse -p/--plain '<from>' '[to]' -- "a  b" -p c

  [ "$status" -eq 0 ]
  [ "$output" = $'parsed\nplain=[1]\narg [a  b]\narg [c]' ]
}

@test "parse_args treats everything after --, and a single dash, as arguments" {
  run parse -p/--plain '[file...]' -- - -- -p --help --

  [ "$status" -eq 0 ]
  [ "$output" = $'parsed\nplain=[]\narg [-]\narg [-p]\narg [--help]\narg [--]' ]
}

@test "parse_args starts clean on each call" {
  parse_args -p/--plain '[file]' -- -p one
  parse_args -q/--quiet '[file]' --

  [ "${!OPTIONS[*]}" = "quiet" ]
  [ "${#ARGS[@]}" -eq 0 ]
}

@test "parse_args stops on an unknown option" {
  local option
  for option in --bogus -b --bogus=1; do
    run --separate-stderr parse -p/--plain '[file]' -- file "$option"

    assert_usage_error "Unknown option '${option%=*}'"
  done
}

@test "parse_args stops on an option without its value" {
  run --separate-stderr parse -o/--output= -- --output

  assert_usage_error "Option '--output' needs a value"
}

@test "parse_args stops on a flag with a value" {
  run --separate-stderr parse -p/--plain -- --plain=yes

  assert_usage_error "Option '--plain' takes no value"
}

@test "parse_args stops on a missing or empty required argument" {
  run --separate-stderr parse '<from>' '<to>' -- a
  assert_usage_error "Missing <to>"

  run --separate-stderr parse '<from>' -- ""
  assert_usage_error "Missing <from>"

  run --separate-stderr parse '<file...>' --
  assert_usage_error "Missing <file...>"
}

@test "parse_args stops on more arguments than the script takes" {
  run --separate-stderr parse '<from>' '[to]' -- a b c
  assert_usage_error "Unexpected argument 'c'"

  run --separate-stderr parse -p/--plain -- a
  assert_usage_error "Unexpected argument 'a'"
}

@test "parse_args takes any number of arguments for a name with dots" {
  run parse '<file...>' -- a b c

  [ "$status" -eq 0 ]
  [ "$output" = $'parsed\narg [a]\narg [b]\narg [c]' ]
}

@test "parse_args shows the help and the version, before it checks the arguments" {
  local flag
  for flag in -h --help; do
    run parse '<file>' -- "$flag"

    [ "$status" -eq 0 ]
    [ "$output" = "help text" ]
  done

  for flag in -v --version; do
    run parse '<file>' -- "$flag"

    [ "$status" -eq 0 ]
    [[ "$output" =~ "version 1.2.3" ]]
  done
}

@test "parse_args calls a display_help that uses the script's own variables" {
  local -r mine="name opt value i max required"
  local var
  for var in $mine; do declare -g "$var=script's"; done
  display_help() { echo "${name} ${opt} ${value} ${i} ${max} ${required}"; }

  run parse '<file>' -- --help

  [ "$status" -eq 0 ]
  [ "$output" = "script's script's script's script's script's script's" ]
}

@test "parse_args lets a script use -v for its own option" {
  run parse -v/--verbose -- -v

  [ "$status" -eq 0 ]
  [ "$output" = $'parsed\nverbose=[1]' ]
}

@test "parse_args uses the script's file name when PROGRAM is not set" {
  run --separate-stderr env -u BASH_ENV -u PS4 bash -c '. scripts/args.sh; parse_args -- -b' some/dir/deploy

  [ "$status" -eq 1 ]
  [[ "$stderr" =~ "Unknown option '-b', see deploy --help" ]]
}

@test "parse_args without -- or with an unknown spec says what is wrong" {
  run parse_args -p/--plain
  [ "$status" -ne 0 ]
  [[ "$output" =~ "parse_args needs -- before the script's arguments" ]]

  run parse_args file -- a
  [ "$status" -ne 0 ]
  [[ "$output" =~ "parse_args does not know 'file'" ]]
}
