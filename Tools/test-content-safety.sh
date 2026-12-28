#!/bin/bash
# Builds and runs the adversarial tests for the app's on-device content filter (macOS, no simulator needed).
set -e
cd "$(dirname "$0")/.."
OUT="${TMPDIR:-/tmp}/content-safety-tests"
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcrun swiftc -swift-version 5 -O \
  Chatbot-ios/Services/ContentSafety.swift Tools/content-safety-tests/stub.swift Tools/content-safety-tests/main.swift -o "$OUT"
"$OUT"
