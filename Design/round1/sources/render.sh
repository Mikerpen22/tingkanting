#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
swiftc sources/*.swift -o sources/render
trap 'rm -f sources/render' EXIT
sources/render "$@"
