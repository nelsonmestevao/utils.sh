# Changelog

All notable changes to this project are listed here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## Unreleased

### Added

- `args.sh`, with `parse_args`. It reads a script's options and arguments,
  answers `--help` and `--version`, and stops on unknown options and on missing
  or extra arguments.
- `require_commands` in `utils.sh` stops the script when a command it needs is
  missing, and names all the missing ones.
- `on_exit` in `execs.sh` runs a command when the script ends. Call it as often
  as you need: it keeps the earlier commands and the caller's `EXIT` trap.
- `save_output` in `execs.sh` writes a command's output to a file only when the
  command succeeds, so a failure never replaces a good file.
- `report_errors` in `logging.sh` prints the command and the line when a failing
  command ends the script. It is off until you call it.

### Fixed

- `ensure_confirmation` rejects `n` even when the caller puts it in `IFS`.
- `ask_for_sudo` returns the error from `sudo -v` and skips the background
  job if the password check fails.
- `load_env_file` reads the file it checked, even if its name starts with
  a dash or a file on `PATH` has the same name. It keeps `set -a` on if the
  caller set it and returns errors from `source`.
- `is_installed` and `not_installed` recognize builtins, functions and
  commands with a leading dash or a trailing newline. `is_installed` fails
  if any command is missing or you give no names.
- `sanitize_name` prints names like `-n` as given.
- `execute` waits through caught signals and returns the command's status.
  It accepts commands that start with a dash and lets them use variables
  like `MSG`. If `mktemp` fails, it returns that error. If a signal kills
  the command, Bash's job message stays hidden.
- `execute` keeps the caller's `EXIT` trap, even in a subshell or POSIX
  mode. Cleanup runs before a trap that may call `exit`. It handles a
  changed `IFS` and a `TMPDIR` that starts with a dash.
- `log_info --label` without a name returns 2. `log_info`, `format` and
  `load_env_file` still match flags by case with `nocasematch` on.
- Log messages and version text keep backslashes with `xpg_echo` on.
  `display_version` handles program names that start with a dash.
- `bold`, `italic`, `underline` and `strikethrough` join words with spaces
  even when the caller changes `IFS`.
- `get_default_repo_branch` finds branches with brace expansion off.
- The scripts load from paths that start with a dash. A function named
  `display_version` no longer blocks the other helpers in a fresh shell.

### Development

- `bin/bump-version` ignores `CDPATH` and checks the current version before
  editing the file. It also works in a path that starts with a dash.
- `./test_scripts.sh` runs directly and leaves the caller's
  `non-existing.env` alone. It handles project and temporary paths that
  start with a dash.

## 0.18.0 - 2026-11-15

### Added

- Sourcing any of the scripts on bash older than 4.4 stops with a clear error.
  Before, they failed later with errors like "unbound variable".

### Changed

- `log_info` prints messages that start with `-`, like `-v is set`. Before, it
  stopped the script with "Unsupported flag".
- Sourcing `logging.sh` no longer sets `LOG_LEVEL`. When it is unset or empty,
  the `log_*` functions still show every level, as with `DEBUG`.

### Development

- `increment_scripts_versions.sh` is now `bin/bump-version`. `make lint` checks
  every file in `bin/`.
- Pushing a `vX.Y.Z` tag makes a GitHub release with the notes from this file.
  It fails if the tag does not match `UTILS_VERSION`.
- Added a README.
- Removed the unused GitLab CI script and the sample `.env`.

## 0.17.0 - 2026-11-13

### Changed

These changes can break scripts that rely on the old behavior.

- `log_error`, `log_warn` and `exit_message` print to stderr instead of stdout.
- The `WARN` log level is now `WARNING`. `LOG_LEVEL` ignores case, and an
  unknown level falls back to `INFO`. This includes the old `WARN`.
- `bold`, `italic`, `underline`, `strikethrough`, `exit_message` and
  `help_title_section` print text as given. Escapes like `\n` are no longer
  expanded.
- `execute` shows its spinner only when stdout is a terminal that can save the
  cursor position. Elsewhere it prints just the result line. It no longer
  checks `CI=true`.
- `execute` writes its temp file to `$TMPDIR` instead of `/tmp`.
- `ensure_confirmation` accepts `yes` in any case. With no input at all, it
  cancels.
- `datetime` and `timestamp` use `date -u`, so they also work with BSD and
  macOS `date`.

### Added

- `UTILS_VERSION` in `helpers.sh` holds the version that every script prints
  when it runs directly.

### Removed

- The `import` function. Source the scripts directly instead.

### Fixed

- Sourcing `utils.sh` on its own no longer breaks the `log_*` functions and
  `load_env_file` with "unbound variable". Sourcing `logging.sh` first is no
  longer needed.
- Logging also works when `logging.sh` is sourced inside a function.
- With no `TERM` (cron, Docker) or `TERM=dumb`, sourcing the scripts no longer
  ends scripts that use `set -e`. Colors are empty instead.
- `execute`:
  - Sets up its cleanup on exit correctly. In 0.16.0, the `EXIT` trap ran the
    script's own second argument (`$2`) as a command.
  - Keeps the caller's `EXIT` trap instead of replacing it.
  - Reports a failing command under `set -e`, instead of ending the script
    before it prints the result.
  - Keeps the script's exit code when background jobs are still running at
    exit. Before, it could change to 143.
  - Shows the last error line even when it has no trailing newline.
  - Removes its temp file when the script is killed.
  - Spinner frames no longer break in the C locale.
- `log_info -- message` prints the messages after `--`.
- A lowercase `LOG_LEVEL`, like `info`, no longer fails with "unbound
  variable".
- Log labels with spaces or underscores print as given.
- Log lines fit narrow terminals, also when stdin is not a terminal.
- `load_env_file` exports variables named `file`, `debug` or `lines`, and no
  longer overwrites the caller's `lines` variable.
- `format` prints text like `-n`, and no longer loops forever on a flag that
  has no value.
- `help_title_section` joins words with spaces even when the caller changes
  `IFS`.

### Development

- `make lint` now fails when shellcheck finds a problem, and checks every
  shell file. CI runs it.
- `bin/setup` installs one list of packages per OS, including `shellcheck` and
  `kcov`. On Arch it no longer runs a full system upgrade for each package.
  CI uses it.
- `increment_scripts_versions.sh` bumps the one version in `helpers.sh`, and
  fails on an unknown part instead of doing a patch bump.
- Added a Nix flake dev shell and a test coverage report with kcov in CI.
- Added tests for each fix, and for `ask_for_sudo`, the spinner and the colors.
