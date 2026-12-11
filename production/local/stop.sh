#!/usr/bin/env bash
source "$(dirname "$0")/common.sh"
# Stop the foreground start.sh supervisor with Ctrl-C before stopping DB.
assert_disposable_project
dc stop
