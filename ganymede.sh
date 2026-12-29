#!/usr/bin/env bash
root=$(cd "$(dirname "$0")" && pwd -P) || exit 2
source "$root/shell/mission.sh" "$@"
