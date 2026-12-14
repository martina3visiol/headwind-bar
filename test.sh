#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
swiftc Sources/FanProtocol.swift Sources/WindowLayout.swift Sources/ConnectionSearch.swift Tests/main.swift -o build/protocol-tests
build/protocol-tests
