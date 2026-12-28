#!/usr/bin/env bats

load test_helper
load ../scripts/execs.sh

setup() {
  # Keep execute's temporary files in a folder of their own
  export TMPDIR="${BATS_TEST_TMPDIR}/tmp"
  mkdir -p "$TMPDIR"
}

# Run code in a child shell, after sourcing execs.sh.
# Extra arguments become $1, $2, ... in the code.
run_in_bash() {
  run_clean bash -c ". scripts/execs.sh; $1" bash "${@:2}"
}

@test "__set_trap registers the given command" {
  __set_trap EXIT __execute_cleanup

  [[ "$(trap -p EXIT)" =~ "__execute_cleanup" ]]
}

@test "__set_trap keeps the commands already there and adds its own once" {
  run_in_bash '
    trap "echo cleanup" EXIT
    __set_trap EXIT "echo added"
    __set_trap EXIT "echo added"'

  [ "$status" -eq 0 ]
  [ "$output" = $'cleanup\nadded' ]
}

@test "__set_trap works after a trap that ends in a comment or a newline" {
  local trap_cmd
  for trap_cmd in "echo cleanup # tidy" $'echo cleanup\n'; do
    run_in_bash 'trap "$1" EXIT; __set_trap EXIT "echo added"' "$trap_cmd"

    [ "$status" -eq 0 ]
    [ "$output" = $'cleanup\nadded' ]
  done
}

@test "__set_trap in a subshell leaves out the parent's commands" {
  run_in_bash '
    trap "echo parent" EXIT
    echo "$(__set_trap EXIT __execute_cleanup; trap -p EXIT)"'

  [ "$output" = $'trap -- \'__execute_cleanup\' EXIT\nparent' ]
}

@test "__execute_cleanup ends the running jobs and removes the output file" {
  sleep 30 &
  local -r pid=$!
  __EXECUTE_OUTPUT="$(mktemp)"

  __execute_cleanup

  run kill -0 "$pid"
  [ "$status" -ne 0 ]
  [ ! -e "$__EXECUTE_OUTPUT" ]
}

@test "__print_result with success" {
  run __print_result 0 "message"

  [ "$status" -eq 0 ]
  [ "$output" = " • message ${GREEN}✓${RESET}" ]
}

@test "__print_result with failure" {
  run __print_result 2 "message"

  [ "$status" -eq 0 ]
  [ "$output" = " • message ${RED}⨯${RESET}" ]
}

@test "__show_spinner shows a frame for each check while the process runs" {
  # The C locale counts bytes, so this also checks that the multibyte
  # frames are not cut in pieces
  local LC_ALL=C
  tput() { :; }
  sleep() { :; }
  # The process is running for two checks, then ends
  local checks=0
  kill() { ((checks++ < 2)); }

  run __show_spinner 1234 "Working"

  [ "$status" -eq 0 ]
  [ "${#lines[@]}" -eq 2 ]
  [ "${lines[0]}" = " • Working ⡿" ]
  [ "${lines[1]}" = " • Working ⣟" ]
}

@test "execute with a successful command" {
  run execute "true" "Doing nothing"

  [ "$status" -eq 0 ]
  # No spinner frames outside a terminal, only the result
  [ "$output" = " • Doing nothing ${GREEN}✓${RESET}" ]
}

@test "execute uses the command as the default message" {
  run execute "true"

  [ "$status" -eq 0 ]
  [ "$output" = " • true ${GREEN}✓${RESET}" ]
}

@test "execute with a failing command" {
  run execute "echo first >&2; echo second >&2; exit 3" "Failing"

  [ "$status" -eq 3 ]
  [ "${lines[0]}" = " • Failing ${RED}⨯${RESET}" ]
  [ "${lines[1]}" = "    ↳ ${RED}ERROR${RESET}: first" ]
  [ "${lines[2]}" = "    ↳ ${RED}ERROR${RESET}: second" ]
}

@test "execute prints the message and error lines as they are" {
  run execute "echo '  C:\\new' >&2; printf 'no newline' >&2; false" 'Path C:\temp'

  [ "$status" -eq 1 ]
  [ "${lines[0]}" = " • Path C:\\temp ${RED}⨯${RESET}" ]
  [ "${lines[1]}" = "    ↳ ${RED}ERROR${RESET}:   C:\\new" ]
  [ "${lines[2]}" = "    ↳ ${RED}ERROR${RESET}: no newline" ]
}

@test "execute with a failing command reports it under errexit" {
  # `run` ignores errexit, so use a child shell
  run_in_bash "execute 'exit 3' 'Failing'; echo unreachable"

  [ "$status" -eq 3 ]
  [[ "$output" =~ "• Failing ${RED}⨯${RESET}" ]]
  [[ ! "$output" =~ "unreachable" ]]
}

@test "execute keeps the caller's EXIT trap" {
  run_in_bash 'trap "echo cleanup" EXIT; execute true Working'

  [ "$status" -eq 0 ]
  [ "${lines[-1]}" = "cleanup" ]
}

@test "on exit, running jobs end and the exit code stays the same" {
  run_in_bash 'execute true Working; sleep 30 &>/dev/null & echo "$!" >"$1"; exit 0' \
    "${BATS_TEST_TMPDIR}/pid"

  [ "$status" -eq 0 ]
  [[ ! "$output" =~ "No such process" ]]
  run kill -0 "$(<"${BATS_TEST_TMPDIR}/pid")"
  [ "$status" -ne 0 ]
}

@test "execute removes its temporary file" {
  run execute "echo boom >&2; false" "Failing"

  [ "$status" -eq 1 ]
  [ -z "$(ls -A "$TMPDIR")" ]
}

@test "execute removes its temporary file when the script is killed" {
  # The command kills the script ($$) in the middle of `execute`. `exec`, so
  # the cleanup ends the sleep too, instead of leaving it to hold bats' output.
  run_in_bash 'execute "kill -TERM \$\$; exec sleep 5" Working'

  [ "$status" -eq 143 ]
  [ -z "$(ls -A "$TMPDIR")" ]
}

@test "execute shows a spinner on a terminal" {
  run_in_terminal xterm '. scripts/execs.sh; execute "sleep 0.1" Sleeping'

  [ "$status" -eq 0 ]
  [[ "$output" == *"Sleeping ⡿"* ]]
  [[ "$output" == *"Sleeping "*"✓"* ]]
}

@test "execute on a terminal without cursor support shows only the result" {
  local term
  for term in dumb ""; do
    run_in_terminal "$term" '. scripts/execs.sh; execute "sleep 0.05" Sleeping; echo after'

    [ "$status" -eq 0 ]
    [[ "$output" != *"⡿"* ]]
    [[ "$output" == *"Sleeping ✓"*"after"* ]]
  done
}

@test "execute keeps a subshell's own EXIT trap" {
  run_in_bash '
    trap "echo parent" EXIT
    (trap "echo child" EXIT; execute true >/dev/null)'

  [ "$status" -eq 0 ]
  [ "$output" = $'child\nparent' ]
}

@test "execute adds cleanup even if another trap mentions its name" {
  run_in_bash '
    trap "echo before__execute_cleanup" EXIT
    execute true >/dev/null
    __EXECUTE_OUTPUT=$(mktemp)'

  [ "$output" = before__execute_cleanup ]
  [ -z "$(ls -A "$TMPDIR")" ]
}

@test "__execute_cleanup handles more than one job with a custom IFS" {
  run_in_bash '
    sleep 1 &>/dev/null &
    sleep 1 &>/dev/null &
    IFS=:
    __execute_cleanup
    jobs -pr
    wait'

  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "execute returns a failed mktemp status when the caller checks it" {
  run_in_bash '
    mktemp() { return 7; }
    execute true || exit $?'

  [ "$status" -eq 7 ]
  [ -z "$output" ]
}

@test "execute accepts a command name that starts with a dash" {
  run_in_bash '
    function -tool() { :; }
    execute -tool Working'

  [ "$status" -eq 0 ]
  [[ "$output" == *"Working "*"✓"* ]]
}

@test "execute waits for the command after a trapped signal" {
  run_in_bash '
    trap ":" USR1
    execute "sleep 0.05; kill -USR1 \$\$; sleep 0.05; echo done; exit 9" Working'

  [ "$status" -eq 9 ]
  [[ "$output" == *done* ]]
}

@test "execute cleans up before a caller's EXIT trap exits" {
  run_in_bash '
    trap "echo caller; exit" EXIT
    execute "kill -TERM \$\$; exec sleep 1" Working'

  [ "$output" = caller ]
  [ -z "$(ls -A "$TMPDIR")" ]
}

@test "execute keeps the status seen by the caller's EXIT trap" {
  run_in_bash '
    trap "echo status=\$?" EXIT
    execute true >/dev/null
    exit 23'

  [ "$status" -eq 23 ]
  [ "$output" = status=23 ]
}

@test "execute keeps an exit status above 128" {
  run_in_bash 'execute "exit 143" Working'

  [ "$status" -eq 143 ]
  [[ "$output" == *"Working "*"⨯"* ]]
}

@test "execute ignores the empty EXIT trap in POSIX mode" {
  run_in_bash 'set -o posix; execute true >/dev/null'

  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "execute lets commands read and set the caller's variable names" {
  run_in_bash '
    MSG=outside
    execute "echo \$MSG; MSG=inside; echo \$MSG; exit 4" Working'

  [ "$status" -eq 4 ]
  [[ "$output" == *outside*inside* ]]
}

@test "execute removes its file when TMPDIR starts with a dash" {
  run_in_bash '
    cd "$TMPDIR"
    mkdir -- -tmp
    export TMPDIR=-tmp
    execute true Working
    [ -z "$(ls -A -- -tmp)" ]'

  [ "$status" -eq 0 ]
}

@test "execute hides Bash's killed-job diagnostic with and without errexit" {
  bats_require_minimum_version 1.5.0
  local option
  for option in -e +e; do
    run --separate-stderr env -u BASH_ENV -u PS4 bash -c '
      . scripts/execs.sh
      set "$1"
      execute "kill -KILL \$BASHPID" dies' bash "$option"

    [ "$status" -eq 137 ]
    [[ "$output" == *"dies "*"⨯"* ]]
    [ -z "$stderr" ]
  done
}

@test "execute keeps both output streams of an EXIT trap during wait" {
  bats_require_minimum_version 1.5.0
  run --separate-stderr env -u BASH_ENV -u PS4 bash -c '
    . scripts/execs.sh
    trap "echo out; echo err >&2" EXIT
    execute "sleep 0.05; kill -TERM \$\$; exec sleep 1" Working'

  [ "$status" -eq 143 ]
  [ "$output" = out ]
  [ "$stderr" = err ]
}

@test "on_exit runs each command as given, in order, when the script ends" {
  run_in_bash 'on_exit printf "[%s]" "a  b" "\$HOME" "it'"'"'s" "*" ""; on_exit echo last; echo body'

  [ "$status" -eq 0 ]
  [ "$output" = $'body\n[a  b][$HOME][it\'s][*][]last' ]
}

@test "on_exit runs when a command fails or the script is killed" {
  run_in_bash 'on_exit echo cleanup; (exit 7); echo unreachable'
  [ "$status" -eq 7 ]
  [ "$output" = "cleanup" ]

  run_in_bash 'on_exit echo cleanup; kill -TERM $$; sleep 5'
  [ "$status" -eq 143 ]
  [ "$output" = "cleanup" ]
}

@test "a failing on_exit command stops neither the others nor the exit code" {
  run_in_bash 'on_exit false; on_exit echo last; exit 3'

  [ "$status" -eq 3 ]
  [ "$output" = "last" ]
}

@test "on_exit keeps the caller's EXIT trap, and works with execute" {
  run_in_bash 'trap "echo caller \$?" EXIT; on_exit echo mine; execute "exit 4" Working'

  [ "$status" -eq 4 ]
  [ "${lines[1]}" = "caller 4" ]
  [ "${lines[2]}" = "mine" ]
  [ -z "$(ls -A "$TMPDIR")" ]
}

@test "on_exit in a subshell runs only that subshell's commands" {
  run_in_bash 'on_exit echo parent; (on_exit echo child; echo inside); echo body'

  [ "$status" -eq 0 ]
  [ "$output" = $'inside\nchild\nbody\nparent' ]
}
