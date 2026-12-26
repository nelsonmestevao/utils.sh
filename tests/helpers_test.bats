#!/usr/bin/env bats

load test_helper
load ../scripts/helpers.sh

@test "display_version without figlet" {
  command() { [ "${2:-}" = "figlet" ] && return 1 || builtin command "$@"; }

  run display_version 1.2.3 program

  [ "$status" -eq 0 ]
  [ "$output" = "program script version 1.2.3" ]
}

@test "display_version with figlet" {
  mkdir -p "${BATS_TEST_TMPDIR}/bin"
  printf '#!/usr/bin/env bash\nif [ "$1" = -- ]; then shift; fi\necho "FIGLET $*"\n' >"${BATS_TEST_TMPDIR}/bin/figlet"
  chmod +x "${BATS_TEST_TMPDIR}/bin/figlet"
  PATH="${BATS_TEST_TMPDIR}/bin:$PATH"

  run display_version 1.2.3 program

  [ "$status" -eq 0 ]
  [[ "${lines[0]}" =~ "FIGLET program script" ]]
  [ "${lines[1]}" = "${RESET}version 1.2.3" ]
}

@test "display_version without version fails" {
  run display_version

  [ "$status" -ne 0 ]
  [[ "$output" =~ "You need to give a version number" ]]
}

@test "help_title_section uppercases the title" {
  run help_title_section "usage info"

  [ "$status" -eq 0 ]
  [ "$output" = "${BOLD}USAGE INFO${RESET}" ]
}

@test "help_title_section joins words with spaces under a strict IFS" {
  title_with_strict_ifs() {
    local IFS=$'\n\t'
    help_title_section usage info
  }

  run title_with_strict_ifs

  [ "$output" = "${BOLD}USAGE INFO${RESET}" ]
}

@test "running a script directly prints its version" {
  local script
  for script in args execs formatting git helpers logging utils; do
    run_clean bash "scripts/${script}.sh"

    [ "$status" -eq 0 ]
    [[ "${lines[-1]}" =~ version\ [0-9]+\.[0-9]+\.[0-9]+$ ]]
  done
}

@test "sourcing a script prints nothing" {
  run_clean bash -c '. scripts/utils.sh; . scripts/args.sh; . scripts/execs.sh; . scripts/formatting.sh; . scripts/git.sh'

  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "an existing display_version does not block the other helpers" {
  run_clean bash -c 'display_version() { :; }; . scripts/utils.sh; log_info ready; help_title_section title'

  [ "$status" -eq 0 ]
  [[ "$output" == *ready*TITLE* ]]
}

@test "display_version keeps backslashes with xpg_echo" {
  run_clean bash -c '. scripts/helpers.sh; shopt -s xpg_echo; PATH=/dev/null; display_version 1.2.3 "C:\temp"'

  [ "$output" = 'C:\temp script version 1.2.3' ]
}

@test "display_version keeps leading dashes out of figlet options" {
  figlet() {
    [ "$1" = -- ] || return 1
    shift
    printf '%s\n' "$*"
  }

  run display_version 1.2.3 -test

  [ "$status" -eq 0 ]
  [[ "$output" == *"-test script"* ]]
}

@test "modules load from a path with a leading dash, spaces and a glob" {
  cp -R scripts "$BATS_TEST_TMPDIR/-my * scripts"
  cd "$BATS_TEST_TMPDIR"

  run_clean bash -c '
    for file in utils logging formatting execs git helpers; do
      . -- "-my * scripts/$file.sh"
    done
    log_info ready'

  [ "$status" -eq 0 ]
  [[ "$output" == *ready* ]]
}

@test "display_version gets the default name even if it starts with a dash" {
  run_clean bash -c '. scripts/helpers.sh; figlet() { echo "$*"; }; display_version 1.2.3' -tool

  [ "$status" -eq 0 ]
  [[ "$output" == *"-tool script"* ]]
}

@test "exported helpers do not stop a child from printing its version" {
  run_clean bash -c 'set -a; . scripts/helpers.sh; bash scripts/helpers.sh'

  [ "$status" -eq 0 ]
  [[ "${lines[-1]}" == *"version $UTILS_VERSION" ]]
}

@test "an exported version and function do not hide missing colors" {
  run_clean bash -c '
    . scripts/helpers.sh
    export -f display_version
    export UTILS_VERSION
    env -u BLUE bash -c ". scripts/logging.sh; log_info ready"'

  [ "$status" -eq 0 ]
  [[ "$output" == *ready* ]]
}
