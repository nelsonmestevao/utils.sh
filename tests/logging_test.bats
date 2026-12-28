#!/usr/bin/env bats

# For `run --separate-stderr`
bats_require_minimum_version 1.5.0

load test_helper
# `load` sources the file inside a function, which also checks that the
# log levels stay global
load ../scripts/logging.sh

@test "log_error and log_warn print their label and message to stderr" {
  local spec
  for spec in log_error:FAIL log_warn:WARN; do
    run --separate-stderr "${spec%:*}" "message"

    [ "$status" -eq 0 ]
    [ -z "$output" ]
    [[ "${stderr_lines[0]}" =~ ${spec#*:} ]]
    [ "${stderr_lines[1]}" = "• message" ]
  done
}

@test "log_info, log_success and log_debug print their label and message to stdout" {
  local spec
  for spec in log_info:INFO log_success:OK log_debug:DEBUG; do
    run --separate-stderr "${spec%:*}" "message"

    [ "$status" -eq 0 ]
    [ -z "$stderr" ]
    [[ "${lines[0]}" =~ ${spec#*:} ]]
    [ "${lines[1]}" = "• message" ]
  done
}

@test "exit_message prints to stderr" {
  run --separate-stderr exit_message "message"

  [ "$status" -eq 0 ]
  [ -z "$output" ]
  [[ "$stderr" =~ "message" ]]
}

@test "log functions print one line per message" {
  run log_info "first" "second"

  [ "${lines[1]}" = "• first" ]
  [ "${lines[2]}" = "• second" ]
}

@test "log_info with a custom label" {
  run log_info --label "example" "This is a test info message"

  [ "$status" -eq 0 ]
  [[ "${lines[0]}" =~ "EXAMPLE" ]]
  [ "${lines[1]}" = "• This is a test info message" ]
}

@test "log_info keeps spaces and underscores in the label" {
  BLUE="" BOLD="" RESET=""
  tput() { echo 80; }

  run log_info --label "my env_x" "message"

  [ "${lines[0]}" = " MY ENV_X ╞$(repeat ═ 69)" ]
}

@test "log_info treats arguments after -- as messages" {
  run log_info -- "--not-a-flag"

  [ "$status" -eq 0 ]
  [ "${lines[1]}" = "• --not-a-flag" ]
}

@test "log_info prints messages that start with a dash" {
  run log_info "-v is set" "--bogus"

  [ "$status" -eq 0 ]
  [ "${lines[1]}" = "• -v is set" ]
  [ "${lines[2]}" = "• --bogus" ]
}

@test "log lines fit the terminal, up to 80 columns" {
  local spec
  for spec in 120:80 40:40; do
    tput() { echo "${spec%:*}"; }

    run log_info "message"

    [ "${lines[2]}" = "$(repeat ═ "${spec#*:}")" ]
  done
}

@test "log lines are 80 columns wide when the terminal size is unknown" {
  tput() { return 1; }

  run log_info "message"

  [ "$status" -eq 0 ]
  [ "${lines[2]}" = "$(repeat ═ 80)" ]
}

@test "log lines fit the terminal even when stdin is not a terminal" {
  run_in_terminal xterm 'stty cols 40; . scripts/logging.sh; log_info hi </dev/null'

  [ "$status" -eq 0 ]
  [ "${lines[2]%$'\r'}" = "$(repeat ═ 40)" ]
}

@test "log functions work without TERM" {
  run_clean -u TERM bash -c '. scripts/logging.sh; log_info hello'

  [ "$status" -eq 0 ]
  [[ ! "$output" =~ "tput" ]]
  [ "${lines[1]}" = "• hello" ]
  [ "${lines[2]}" = "$(repeat ═ 80)" ]
}

@test "log functions below LOG_LEVEL produce no output" {
  LOG_LEVEL=ERROR

  run log_info "hidden"
  [ "$status" -eq 0 ]
  [ -z "$output" ]

  run log_error "shown"
  [ "${lines[1]}" = "• shown" ]
}

@test "LOG_LEVEL=WARNING shows only warnings and errors, in any case" {
  for LOG_LEVEL in WARNING warning; do
    run log_info "hidden"
    [ -z "$output" ]

    run log_warn "shown"
    [ "${lines[1]}" = "• shown" ]

    run log_error "shown"
    [ "${lines[1]}" = "• shown" ]
  done
}

@test "an unset or empty LOG_LEVEL shows every level" {
  unset LOG_LEVEL
  run log_debug "shown"
  [ "$status" -eq 0 ]
  [ "${lines[1]}" = "• shown" ]

  LOG_LEVEL=""
  run log_debug "shown"
  [ "$status" -eq 0 ]
  [ "${lines[1]}" = "• shown" ]
}

@test "an unknown LOG_LEVEL falls back to INFO" {
  for LOG_LEVEL in bogus WARN; do
    run log_debug "hidden"
    [ "$status" -eq 0 ]
    [ -z "$output" ]

    run log_info "shown"
    [ "${lines[1]}" = "• shown" ]
  done
}

@test "exit_message prints the message as it is" {
  run exit_message 'C:\temp'

  [ "$status" -eq 0 ]
  [ "${lines[0]}" = " ${RED}>>>${RESET} ${BOLD}${YELLOW}C:\\temp${RESET} ${RED}⨯${RESET}" ]
}

@test "log_info returns a usage error for --label without a name" {
  run_clean bash -c '. scripts/logging.sh; log_info --label || echo "status=$?"'

  [ "$status" -eq 0 ]
  [[ "$output" == *"--label"*"status=2"* ]]
}

@test "log messages stay literal with xpg_echo" {
  shopt -s xpg_echo
  run log_info 'C:\temp'

  [ "${lines[1]}" = '• C:\temp' ]
}

@test "log_info treats --LABEL as text even with nocasematch" {
  shopt -s nocasematch
  run log_info --LABEL text

  [ "${lines[1]}" = "• --LABEL" ]
}

# Run the bash code on stdin as a script of its own. The code starts on line 3.
run_with_report_errors() {
  bats_require_minimum_version 1.5.0
  SCRIPT="${BATS_TEST_TMPDIR}/script.sh"
  printf '%s\n' ". scripts/logging.sh" "report_errors" "$(</dev/stdin)" >"$SCRIPT"

  run --separate-stderr env -u BASH_ENV -u PS4 bash "$SCRIPT"
}

@test "report_errors prints the exit code and the lines that led to it" {
  run_with_report_errors <<'SH'
inner() {
  sh -c 'exit 3'
}
inner
echo unreachable
SH

  [ "$status" -eq 3 ]
  [ -z "$output" ]
  [[ "${stderr_lines[0]}" =~ "FAIL" ]]
  [ "${stderr_lines[1]}" = "• Stopped with exit code 3" ]
  [ "${stderr_lines[2]}" = "• at ${SCRIPT}:4" ]
  [ "${stderr_lines[3]}" = "• at ${SCRIPT}:6" ]
}

@test "report_errors reports a failure in a subshell once" {
  run_with_report_errors <<<'(false)'

  [ "$status" -eq 1 ]
  [ "${#stderr_lines[@]}" -eq 4 ]
}

@test "report_errors is silent about exit and failures the script handles" {
  run_with_report_errors <<'SH'
if ! false; then echo handled; fi
false || echo handled
set +e
false
exit 4
SH

  [ "$status" -eq 4 ]
  [ -z "$stderr" ]
  [ "$output" = $'handled\nhandled' ]
}
