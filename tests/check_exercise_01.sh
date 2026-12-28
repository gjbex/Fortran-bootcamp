#!/usr/bin/env bash
# Keep the original entry point for instructors using the Bash workflow.
set -euo pipefail
cd "$(dirname "$0")/.."
pixi run configure
pixi run test -R '^(ex01_|snapshot_io_)'
