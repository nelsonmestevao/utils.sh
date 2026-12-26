#!/usr/bin/env bats

load ../../scripts/utils.sh

@test "ask_for_sudo asks for the password and keeps sudo alive" {
  sudo() { echo "sudo $*" >>"${BATS_TEST_TMPDIR}/calls"; }
  sleep() { :; }
  # Pretend the script has ended, so the keep-alive loop stops
  kill() { return 1; }

  ask_for_sudo
  wait

  [ "$(<"${BATS_TEST_TMPDIR}/calls")" = $'sudo -v\nsudo -n true' ]
}

@test "ask_for_sudo returns a failed password check without starting a job" {
  sudo() {
    echo "$*" >>"$BATS_TEST_TMPDIR/calls"
    return 7
  }
  sleep() { :; }
  kill() { return 1; }

  local result=0
  ask_for_sudo || result=$?
  wait

  [ "$result" -eq 7 ]
  [ "$(<"$BATS_TEST_TMPDIR/calls")" = "-v" ]
}
