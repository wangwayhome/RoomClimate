#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
clang++ -std=c++17 -Wall -Wextra -Werror Tests/sensor.cpp -o "$tmp/sensor"
swiftc -swift-version 5 -module-cache-path "${CLANG_MODULE_CACHE_PATH:-$tmp/modules}" \
    iOS/Climate.swift iOS/Monitor.swift Tests/main.swift -o "$tmp/check"
"$tmp/sensor" | "$tmp/check" "$@"
