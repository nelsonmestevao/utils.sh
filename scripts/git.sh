#!/usr/bin/env bash

set -Eeuo pipefail

# shellcheck source=./helpers.sh
. -- "$(dirname -- "${BASH_SOURCE[0]}")/helpers.sh"

function get_default_repo_branch() {
  # Check if main exists and use instead of master
  command git rev-parse --git-dir &>/dev/null || return
  local prefix branch
  for prefix in heads remotes/origin remotes/upstream; do
    for branch in main trunk mainline default; do
      if command git show-ref -q --verify "refs/$prefix/$branch"; then
        echo "$branch"
        return
      fi
    done
  done
  echo master
}

if [ "$0" = "${BASH_SOURCE[0]}" ]; then display_version "$UTILS_VERSION"; fi
