#!/usr/bin/env bats

# For `run --separate-stderr`
bats_require_minimum_version 1.5.0

setup() {
  SCRIPT="${BATS_TEST_TMPDIR}/script.sh"
}

# Run the bash code on stdin as a script of its own. The code starts on line 3.
run_script() {
  {
    echo ". scripts/logging.sh"
    echo "report_errors"
    cat
  } >"$SCRIPT"

  run --separate-stderr env -u BASH_ENV -u PS4 bash "$SCRIPT"
}

@test "report_errors shows the command, its exit code and its line" {
  run_script <<'SH'
echo before
sh -c 'exit 3'
echo unreachable
SH

  [ "$status" -eq 3 ]
  [ "$output" = "before" ]
  [[ "${stderr_lines[0]}" =~ "FAIL" ]]
  [ "${stderr_lines[1]}" = "• Exit code 3 from: sh -c 'exit 3'" ]
  [ "${stderr_lines[2]}" = "• at ${SCRIPT}:4" ]
  [ "${#stderr_lines[@]}" -eq 4 ]
}

@test "report_errors shows the calls that led to a line in a function" {
  run_script <<'SH'
inner() {
  false
}
outer() { inner; }
outer
SH

  [ "$status" -eq 1 ]
  [ "${stderr_lines[1]}" = "• Exit code 1 from: false" ]
  [ "${stderr_lines[2]}" = "• at ${SCRIPT}:4 in inner" ]
  [ "${stderr_lines[3]}" = "• at ${SCRIPT}:6 in outer" ]
  [ "${stderr_lines[4]}" = "• at ${SCRIPT}:7" ]
}

@test "report_errors names a function called main too" {
  run_script <<'SH'
main() { false; }
main
SH

  [ "${stderr_lines[2]}" = "• at ${SCRIPT}:3 in main" ]
  [ "${stderr_lines[3]}" = "• at ${SCRIPT}:4" ]
}

@test "report_errors says when the exit code comes from a function's return" {
  run_script <<'SH'
check() { return 5; }
check
SH

  [ "$status" -eq 5 ]
  [ "${stderr_lines[1]}" = "• Exit code 5 from: a function called here" ]
  [ "${stderr_lines[2]}" = "• at ${SCRIPT}:4" ]
}

@test "report_errors does not blame the last command of a pipeline" {
  run_script <<<'false | cat'

  [ "$status" -eq 1 ]
  [ "${stderr_lines[1]}" = "• Exit code 1 from: ... | cat" ]
}

@test "report_errors shortens a command of many lines to the first" {
  run_script <<'SH'
x=$(sh -c '
  exit 2
')
SH

  [ "$status" -eq 2 ]
  [ "${stderr_lines[1]}" = "• Exit code 2 from: x=\$(sh -c ' ..." ]
  [[ "${stderr_lines[2]}" =~ "at ${SCRIPT}:" ]]
}

@test "report_errors is silent about failures the script handles" {
  run_script <<'SH'
if ! false; then echo handled; fi
false || echo handled
x=$(false; echo handled)
echo "$x"
set +e
false
echo handled
SH

  [ "$status" -eq 0 ]
  [ -z "$stderr" ]
  [ "$output" = $'handled\nhandled\nhandled\nhandled' ]
}

@test "report_errors is silent when the script calls exit" {
  run_script <<<'exit 4'

  [ "$status" -eq 4 ]
  [ -z "$stderr" ]
}

@test "report_errors reports a failure in a subshell once" {
  run_script <<<'(false)'

  [ "$status" -eq 1 ]
  [ "${#stderr_lines[@]}" -eq 4 ]
}

@test "without report_errors, a failing command ends the script as before" {
  run --separate-stderr env -u BASH_ENV -u PS4 bash -c '. scripts/logging.sh; false; echo unreachable'

  [ "$status" -eq 1 ]
  [ -z "$output" ]
  [ -z "$stderr" ]
}
