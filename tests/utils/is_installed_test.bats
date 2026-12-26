#!/usr/bin/env bats

load ../../scripts/utils.sh

@test "is_installed with an existing command" {
  run is_installed bash
  [ "$status" -eq 0 ]
}

@test "is_installed with a missing command" {
  run is_installed this-command-does-not-exist
  [ "$status" -eq 1 ]
}

@test "not_installed with an existing command" {
  run not_installed bash
  [ "$status" -eq 1 ]
}

@test "not_installed with a missing command" {
  run not_installed this-command-does-not-exist
  [ "$status" -eq 0 ]
}

@test "is_installed finds builtins and functions" {
  is_installed cd
  is_installed log_info
}

@test "is_installed treats a leading dash as part of the command name" {
  PATH="$BATS_TEST_TMPDIR:$PATH"
  touch "$BATS_TEST_TMPDIR/-tool"
  chmod +x "$BATS_TEST_TMPDIR/-tool"

  run is_installed -tool

  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "is_installed rejects a file without execute permission in PATH" {
  PATH="$BATS_TEST_TMPDIR:$PATH"
  touch "$BATS_TEST_TMPDIR/plain-file"

  not_installed plain-file
}

@test "is_installed finds a command whose name ends in a newline" {
  local tool=$'tool *\n'
  PATH="$BATS_TEST_TMPDIR:$PATH"
  touch "$BATS_TEST_TMPDIR/$tool"
  chmod +x "$BATS_TEST_TMPDIR/$tool"

  is_installed "$tool"
}

@test "is_installed does not count a shell keyword as a command" {
  PATH="$BATS_TEST_TMPDIR" not_installed if
}

@test "is_installed requires every command and at least one name" {
  is_installed bash cd log_info
  not_installed bash this-command-does-not-exist
  not_installed this-command-does-not-exist bash
  not_installed cd "" bash
  not_installed
}
