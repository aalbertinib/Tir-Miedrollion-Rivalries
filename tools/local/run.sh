#!/usr/bin/env bash
# tools/run_tests.sh on Windows (Git Bash), in a SEPARATE checkout, windows unfocused on the 2nd monitor.
# Usage: GODOT_EXE=<godot console exe> [PYTHON_EXE=<python.exe>] tools/local/run.sh <checkout> [quick|full|<mode>...] [-j N]
# Make the checkout beside yours: git worktree add ../Tir-Miedrollion-test <branch>, then run from it.
set -u
K="$(cd "$(dirname "$0")" && pwd)"
: "${GODOT_EXE:?GODOT_EXE: the Godot 4.7 console exe, as a Git Bash path}"
cd "${1:?checkout folder}" || exit 1; shift
[ -e override.cfg ] && { echo "override.cfg already exists here: not touching it." >&2; exit 1; }
trap 'rm -f override.cfg' EXIT
printf '[display]\nwindow/size/no_focus=true\nwindow/size/initial_position_type=3\nwindow/size/initial_screen=%s\n' "${QUIET_SCREEN:-1}" > override.cfg
export GODOT_EXE PYTHON_EXE="${PYTHON_EXE:-python}"
PATH="$K/bin:$PATH" GODOT="$K/bin/godot" tools/run_tests.sh "$@"
