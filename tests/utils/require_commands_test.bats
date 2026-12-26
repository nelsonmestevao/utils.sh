#!/usr/bin/env bats

# For `run --separate-stderr`
bats_require_minimum_version 1.5.0

load ../../scripts/utils.sh

@test "require_commands prints nothing when every command is there" {
  run require_commands bash cat

  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "require_commands stops the script and names every missing command" {
  try() {
    require_commands no-such-a bash no-such-b
    echo "unreachable"
  }

  run --separate-stderr try

  [ "$status" -eq 1 ]
  [ -z "$output" ]
  [[ "${stderr_lines[0]}" =~ "FAIL" ]]
  [ "${stderr_lines[1]}" = "• no-such-a is not installed." ]
  [ "${stderr_lines[2]}" = "• no-such-b is not installed." ]
  [[ "${stderr_lines[3]}" =~ "run this script again" ]]
}

@test "require_commands keeps a name with spaces in one piece" {
  run require_commands "no such command"

  [ "$status" -eq 1 ]
  [ "${lines[1]}" = "• no such command is not installed." ]
}
