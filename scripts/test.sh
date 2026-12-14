#!/bin/bash
# Runs the natural language date tests (fixed date: Monday 14 December 2026, Europe/Rome)
set -e
cd "$(dirname "$0")/.."
mkdir -p build
xcrun swiftc -O -swift-version 5 Sources/NaturalDate.swift Tests/main.swift -o build/naturaldate-tests
out=$(TZ=Europe/Rome build/naturaldate-tests)
echo "$out"
echo "$out" | tail -1 | awk -F'[ /]' '{ exit ($1 == $2) ? 0 : 1 }'
