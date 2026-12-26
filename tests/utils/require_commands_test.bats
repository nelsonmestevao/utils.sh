#!/usr/bin/env bats

load ../../scripts/utils.sh

@test "require_commands prints nothing when every command is there" {
  run require_commands bash sed

  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "require_commands stops the script and names every missing command" {
  try() {
    require_commands no-such-a bash no-such-b
    echo "unreachable"
  }

  run try

  [ "$status" -eq 1 ]
  [ "${lines[1]}" = "• no-such-a is not installed." ]
  [ "${lines[2]}" = "• no-such-b is not installed." ]
  [ "${#lines[@]}" -eq 4 ]
}
