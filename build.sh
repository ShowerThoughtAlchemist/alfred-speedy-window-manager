#!/bin/zsh -f
# Speedy Window Manager build script.
#   ./build.sh                build dist/Speedy-Window-Manager.alfredworkflow
#   ./build.sh dist <file>    build the package to another path (the tests use this)
#   ./build.sh check          compile the Swift source (warnings fail it), lint the plists and run the tests
#   ./build.sh clean          remove dist/, build/ and tests/tmp/
set -e
cd "${0:A:h}"
# Everything the workflow needs, and nothing else.
files=(info.plist icon.png items.json wmtool wmtool.swift icons _remote)
case ${1:-dist} in
  dist)
    out=${2:-dist/Speedy-Window-Manager.alfredworkflow}
    out=${out:A}
    mkdir -p "${out:h}"
    rm -f "$out"
    (cd workflow && zip -qrX "$out" $files -x '*/.*' -x '.*')
    echo "Built ${out#$PWD/}"
    ;;
  check)
    mkdir -p build
    # Same flags as the launcher. If Xcode's licence hasn't been accepted, use the Command Line Tools.
    opts=(-swift-version 5 -O -o build/wmtool workflow/wmtool.swift)
    xcrun swiftc $opts 2>build/compile.log ||
      DEVELOPER_DIR=/Library/Developer/CommandLineTools xcrun swiftc $opts 2>build/compile.log ||
      { cat build/compile.log; exit 1; }
    if grep -q 'warning:' build/compile.log; then cat build/compile.log; echo "Fix the compiler warnings above"; exit 1; fi
    plutil -lint workflow/info.plist workflow/_remote/pages/*.data
    ./tests/run-tests.sh
    ;;
  clean)
    rm -rf dist build tests/tmp
    ;;
  *) echo "usage: ./build.sh [dist [file]|check|clean]"; exit 1 ;;
esac
