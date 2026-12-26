#!/usr/bin/env bats

# For `run --separate-stderr`
bats_require_minimum_version 1.5.0

load ../test_helper

setup() {
  FILE="${BATS_TEST_TMPDIR}/my file.txt"
}

# Run code in a child shell, after sourcing execs.sh.
# Extra arguments become $1, $2, ... in the code.
run_in_bash() {
  run_clean bash -c ". scripts/execs.sh; $1" bash "${@:2}"
}

@test "save_output writes the command's output to the file" {
  run_in_bash 'save_output "$1" printf "%s\n" "a  b" c' "$FILE"

  [ "$status" -eq 0 ]
  [ -z "$output" ]
  [ "$(<"$FILE")" = $'a  b\nc' ]
  [ ! -e "${FILE}.part" ]
}

@test "save_output leaves the old file alone when the command fails" {
  echo old >"$FILE"

  run_in_bash 'save_output "$1" sh -c "echo half; exit 4"; echo unreachable' "$FILE"

  [ "$status" -eq 4 ]
  [ -z "$output" ]
  [ "$(<"$FILE")" = "old" ]
  [ ! -e "${FILE}.part" ]
}

@test "save_output in an if returns the failure, and makes no file" {
  run_in_bash 'if ! save_output "$1" false; then echo handled; fi' "$FILE"

  [ "$status" -eq 0 ]
  [ "$output" = "handled" ]
  [ ! -e "$FILE" ]
  [ ! -e "${FILE}.part" ]
}

@test "save_output shows the command's errors" {
  run --separate-stderr env -u BASH_ENV -u PS4 bash -c \
    '. scripts/execs.sh; save_output "$1" sh -c "echo oops >&2"' bash "$FILE"

  [ "$status" -eq 0 ]
  [ "$stderr" = "oops" ]
  [ ! -s "$FILE" ]
}

@test "save_output passes its input to the command" {
  run_in_bash 'printf "b\na\n" | save_output "$1" sort' "$FILE"

  [ "$status" -eq 0 ]
  [ "$(<"$FILE")" = $'a\nb' ]
}

@test "save_output finds a relative file after the command changes folder" {
  run_in_bash 'cd "$1"; list() { cd /; echo done; }; save_output out.txt list' "$BATS_TEST_TMPDIR"

  [ "$status" -eq 0 ]
  [ "$(<"${BATS_TEST_TMPDIR}/out.txt")" = "done" ]
}

@test "save_output runs a function that uses the script's own variables" {
  run_in_bash 'file=mine; exitCode=mine; show() { echo "$file $exitCode"; }; save_output "$1" show' "$FILE"

  [ "$status" -eq 0 ]
  [ "$(<"$FILE")" = "mine mine" ]
}

@test "save_output keeps a link and writes to the file it points to" {
  # Two relative links in different folders, so each needs its own folder
  mkdir "${BATS_TEST_TMPDIR}/links" "${BATS_TEST_TMPDIR}/data"
  ln -s ../data/second "${BATS_TEST_TMPDIR}/links/first"
  ln -s real "${BATS_TEST_TMPDIR}/data/second"
  echo old >"${BATS_TEST_TMPDIR}/data/real"

  run_in_bash 'cd "$1"; save_output links/first echo new' "$BATS_TEST_TMPDIR"

  [ "$status" -eq 0 ]
  [ -L "${BATS_TEST_TMPDIR}/links/first" ]
  [ -L "${BATS_TEST_TMPDIR}/data/second" ]
  [ "$(<"${BATS_TEST_TMPDIR}/data/real")" = "new" ]
  [ "$(ls "${BATS_TEST_TMPDIR}/links" "${BATS_TEST_TMPDIR}/data" | grep -c part)" -eq 0 ]
}

@test "save_output makes the file that a link points to when it is missing" {
  ln -s "${BATS_TEST_TMPDIR}/real" "$FILE"

  run_in_bash 'save_output "$1" echo new' "$FILE"

  [ "$status" -eq 0 ]
  [ -L "$FILE" ]
  [ "$(<"${BATS_TEST_TMPDIR}/real")" = "new" ]
}

@test "save_output leaves the target of a link alone when the command fails" {
  echo old >"${BATS_TEST_TMPDIR}/real"
  ln -s real "$FILE"

  run_in_bash 'save_output "$1" sh -c "echo half; exit 4"' "$FILE"

  [ "$status" -eq 4 ]
  [ -L "$FILE" ]
  [ "$(<"$FILE")" = "old" ]
  [ ! -e "${BATS_TEST_TMPDIR}/real.part" ]
}

@test "save_output fails on links that point to each other" {
  ln -s two "${BATS_TEST_TMPDIR}/one"
  ln -s one "${BATS_TEST_TMPDIR}/two"

  run_in_bash 'save_output "$1" echo new' "${BATS_TEST_TMPDIR}/one"

  [ "$status" -ne 0 ]
  [ -L "${BATS_TEST_TMPDIR}/one" ]
  [ -L "${BATS_TEST_TMPDIR}/two" ]
}

@test "save_output fails on a folder, and puts nothing in it" {
  run_in_bash 'save_output "$1" echo new' "$BATS_TEST_TMPDIR"

  [ "$status" -ne 0 ]
  [ -z "$(ls -A "$BATS_TEST_TMPDIR")" ]
}

@test "save_output removes the unfinished file when the script is killed" {
  # The cd checks that a relative path is still found on exit
  run_in_bash 'cd "$1"; slow() { echo half; cd /; kill -TERM $$; sleep 5; }; save_output out.txt slow' \
    "$BATS_TEST_TMPDIR"

  [ "$status" -eq 143 ]
  [ -z "$(ls -A "$BATS_TEST_TMPDIR")" ]
}
