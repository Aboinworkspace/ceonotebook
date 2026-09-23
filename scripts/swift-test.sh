#!/usr/bin/env bash
# Run `swift test` for a package. Works with full Xcode or with only the Command Line Tools,
# which ship Swift Testing but don't put it on the default search path.
# Usage: scripts/swift-test.sh packages/InkEngine [extra swift test args]
set -euo pipefail
pkg="${1:?package path}"; shift
flags=()
if [[ "$(xcode-select -p)" == *CommandLineTools* ]]; then
  fw=/Library/Developer/CommandLineTools/Library/Developer/Frameworks
  lib=/Library/Developer/CommandLineTools/Library/Developer/usr/lib
  flags=(-Xswiftc "-F$fw" -Xlinker "-F$fw" -Xlinker -rpath -Xlinker "$fw" -Xlinker -rpath -Xlinker "$lib")
fi
exec swift test --package-path "$pkg" "${flags[@]}" "$@"
