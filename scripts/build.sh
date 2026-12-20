#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
case "${1:-release}" in
  debug) export BLOOM_FLAGS=-DDEBUG ;;
  release) unset BLOOM_FLAGS ;;
  *) echo 'Usage: scripts/build.sh [release|debug]' >&2; exit 2 ;;
esac
exec bash scripts/bloom.sh
