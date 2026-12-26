#!/usr/bin/env bats

load test_helper

setup() {
  cd "$BATS_TEST_TMPDIR"
  mkdir bin scripts
  cp "$BATS_TEST_DIRNAME/../bin/bump-version" bin/
  echo 'UTILS_VERSION=1.2.3' >scripts/helpers.sh
}

@test "bump-version ignores CDPATH and updates its own copy" {
  mkdir -p other/bin other/scripts
  echo 'UTILS_VERSION=4.5.6' >other/scripts/helpers.sh

  run_clean CDPATH="$PWD/other" bin/bump-version minor

  [ "$status" -eq 0 ]
  [ "$(<scripts/helpers.sh)" = 'UTILS_VERSION=1.3.0' ]
  [ "$(<other/scripts/helpers.sh)" = 'UTILS_VERSION=4.5.6' ]
}

@test "bump-version fails when the version is missing or incomplete" {
  local line
  for line in '# no version' 'UTILS_VERSION=1.2'; do
    echo "$line" >scripts/helpers.sh

    run_clean bin/bump-version patch

    [ "$status" -ne 0 ]
    [ "$(<scripts/helpers.sh)" = "$line" ]
  done
}

@test "the demo skips a real non-existing.env in the current directory" {
  echo 'touch read-by-demo' >non-existing.env

  run_clean bash "$BATS_TEST_DIRNAME/../test_scripts.sh" <<<yes

  [ "$status" -eq 0 ]
  [ ! -e read-by-demo ]
  [[ "$output" == *"file not found"* ]]
}

@test "the demo accepts a project path starting with a dash" {
  mkdir -- '-my project'
  cp -R "$BATS_TEST_DIRNAME/../scripts" "$BATS_TEST_DIRNAME/../test_scripts.sh" './-my project/'

  run_clean bash -- '-my project/test_scripts.sh' <<<yes

  [ "$status" -eq 0 ]
  [[ "$output" == *"Are you sure"* ]]
}

@test "the demo runs directly as shown in the README" {
  run_clean "$BATS_TEST_DIRNAME/../test_scripts.sh" <<<yes

  [ "$status" -eq 0 ]
  [[ "$output" == *"Are you sure"* ]]
}

@test "bump-version accepts a project path starting with a dash" {
  mkdir -- -project
  cp -R bin scripts ./-project/

  run_clean bash -- -project/bin/bump-version

  [ "$status" -eq 0 ]
  [ "$(<./-project/scripts/helpers.sh)" = 'UTILS_VERSION=1.2.4' ]
}

@test "the demo removes its file when TMPDIR starts with a dash" {
  mkdir -- -tmp
  run_clean TMPDIR=-tmp bash "$BATS_TEST_DIRNAME/../test_scripts.sh" <<<yes

  [ "$status" -eq 0 ]
  [ -z "$(ls -A -- -tmp)" ]
}
