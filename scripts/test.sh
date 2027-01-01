#!/bin/zsh
set -euo pipefail
cd "${0:A:h:h}"
mkdir -p build
cp Resources/lamp-*.webp build/
swiftc -swift-version 5 -whole-module-optimization -Onone -warnings-as-errors \
  -target "$(uname -m)-apple-macos13.0" Sources/{Model,Controller,Discovery,Bridge,Lamp,Panel,Glass,MenuBar}.swift \
  Tests/*.swift -o build/tests
build/tests "$@"
