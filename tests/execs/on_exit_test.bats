#!/usr/bin/env bats

load ../test_helper

# Run code in a child shell, after sourcing execs.sh.
# Extra arguments become $1, $2, ... in the code.
run_in_bash() {
  run_clean bash -c ". scripts/execs.sh; $1" bash "${@:2}"
}

@test "on_exit runs the commands when the script ends, the newest first" {
  run_in_bash 'on_exit echo first; on_exit echo second; echo body'

  [ "$status" -eq 0 ]
  [ "$output" = $'body\nsecond\nfirst' ]
}

@test "on_exit keeps each argument as it is" {
  run_in_bash 'on_exit printf "[%s]" "a  b" "\$HOME" "it'"'"'s" "*" ""'

  [ "$output" = "[a  b][\$HOME][it's][*][]" ]
}

@test "on_exit runs the commands when a command fails, and keeps the exit code" {
  run_in_bash 'on_exit echo cleanup; (exit 7); echo unreachable'

  [ "$status" -eq 7 ]
  [ "$output" = "cleanup" ]
}

@test "on_exit runs the commands when the script is killed" {
  run_in_bash 'on_exit echo cleanup; kill -TERM $$; sleep 5'

  [ "$status" -eq 143 ]
  [ "$output" = "cleanup" ]
}

@test "a failing on_exit command stops neither the others nor the exit code" {
  run_in_bash 'on_exit echo last; on_exit false; exit 3'

  [ "$status" -eq 3 ]
  [ "$output" = "last" ]
}

@test "on_exit keeps the caller's EXIT trap, and works with execute" {
  run_in_bash 'trap "echo caller" EXIT; on_exit echo mine; execute true Working; on_exit echo later'

  [ "$status" -eq 0 ]
  [ "${lines[1]}" = "caller" ]
  [ "${lines[2]}" = "later" ]
  [ "${lines[3]}" = "mine" ]
}

@test "on_exit in a subshell runs only that subshell's commands, when it ends" {
  run_in_bash 'on_exit echo parent; (on_exit echo child; echo inside); echo body'

  [ "$status" -eq 0 ]
  [ "$output" = $'inside\nchild\nbody\nparent' ]
}

@test "on_exit in a subshell works with execute" {
  run_in_bash '(on_exit echo child; execute true Working); echo body'

  [ "$status" -eq 0 ]
  [ "${lines[1]}" = "child" ]
  [ "${lines[2]}" = "body" ]
}

@test "on_exit runs a function that uses the script's own variables, or on_exit" {
  run_in_bash 'i=mine; cmd=mine; tidy() { echo "$i $cmd"; on_exit echo nested; }; on_exit echo last; on_exit tidy'

  [ "$status" -eq 0 ]
  [ "$output" = $'mine mine\nnested\nlast' ]
}

@test "on_exit without a command fails" {
  run_in_bash 'on_exit'

  [ "$status" -ne 0 ]
  [[ "$output" =~ "on_exit needs a command" ]]
}
