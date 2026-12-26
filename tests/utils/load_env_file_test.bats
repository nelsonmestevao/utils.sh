#!/usr/bin/env bats

# Only utils.sh, which must bring the logging functions with it
load ../../scripts/utils.sh

setup() {
  cd "$BATS_TEST_TMPDIR"
  cat <<'ENV' >test.env
var1=expected_value1
var2=expected_value2
var3=expected_value3
var4="Hello World"
ENV
}

@test "load_env_file with filename" {
  run load_env_file test.env

  [ "$status" -eq 0 ]
  [[ "${lines[1]}" =~ Loading\ .*test.env.*\.\.\. ]]
}

@test "load_env_file exports the variables" {
  load_env_file test.env >/dev/null

  [ "${var1}" = "expected_value1" ]
  [ "${var2}" = "expected_value2" ]
  [ "${var3}" = "expected_value3" ]
  [ "${var4}" = "Hello World" ]
  [[ "$(declare -p var1)" =~ "declare -x" ]]
}

@test "load_env_file uses .env by default" {
  echo "from_default=yes" >.env

  load_env_file >/dev/null

  [ "${from_default}" = "yes" ]
}

@test "load_env_file with debug flag" {
  run load_env_file --debug test.env

  [ "$status" -eq 0 ]
  [[ "${lines[4]}" =~ "var1=expected_value1" ]]
  [[ "${lines[5]}" =~ "var2=expected_value2" ]]
  [[ "${lines[6]}" =~ "var3=expected_value3" ]]
  [[ "${lines[7]}" =~ "var4=\"Hello World\"" ]]
}

@test "load_env_file exports variables named file, debug and lines" {
  printf 'file=from_env\ndebug=from_env\nlines=from_env\n' >names.env

  load_env_file --debug names.env >/dev/null

  [ "${file}" = "from_env" ]
  [ "${debug}" = "from_env" ]
  [ "${lines}" = "from_env" ]
  [[ "$(declare -p file)" =~ "declare -x" ]]
}

@test "load_env_file with non existing env file" {
  run load_env_file --debug non_existing.env

  [ "$status" -eq 0 ]
  [[ "${lines[1]}" =~ non_existing.env\ file\ not\ found,\ skipping\.\.\. ]]
}

@test "load_env_file reads the local file even if PATH has a match" {
  mkdir bin
  echo 'var1=wrong_file' >bin/test.env
  PATH="$PWD/bin:$PATH"

  load_env_file test.env

  [ "$var1" = expected_value1 ]
}

@test "load_env_file accepts a file name that starts with a dash" {
  echo 'from_dash=yes' >-local.env

  load_env_file -local.env

  [ "$from_dash" = yes ]
}

@test "load_env_file leaves allexport on if the caller set it" {
  set -a
  load_env_file test.env

  [[ $- == *a* ]]
}

@test "load_env_file returns the file's failure when the caller checks it" {
  echo 'return 17' >fail.env
  local result=0

  load_env_file fail.env || result=$?

  [ "$result" -eq 17 ]
  [[ $- != *a* ]]
}

@test "load_env_file treats -D as a filename even with nocasematch" {
  shopt -s nocasematch
  echo 'value=default' >.env
  echo 'value=chosen' >-D

  load_env_file -D

  [ "$value" = chosen ]
}
