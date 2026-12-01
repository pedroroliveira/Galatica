#!/bin/zsh
# Run from any directory. Requires Xcode and an active macOS desktop session for the app smoke test.
set -eu
cd "$(dirname "$0")/.."
mkdir -p build/validation
swift test --arch x86_64 > build/validation/unit-tests.log 2>&1
xcodebuild -project Galatica.xcodeproj -scheme Galatica -configuration Debug \
  -arch x86_64 -derivedDataPath build CODE_SIGNING_ALLOWED=NO build \
  > build/validation/debug-build.log 2>&1
lipo build/Build/Products/Debug/Galatica.app/Contents/MacOS/Galatica -verify_arch x86_64
build/Build/Products/Debug/Galatica.app/Contents/MacOS/Galatica \
  --smoke-test --report "$PWD/build/validation/smoke.json" \
  > build/validation/smoke.log 2>&1
xcodebuild -project Galatica.xcodeproj -scheme Galatica -configuration Release \
  -arch x86_64 -derivedDataPath build CODE_SIGNING_ALLOWED=NO build \
  > build/validation/release-build.log 2>&1
lipo build/Build/Products/Release/Galatica.app/Contents/MacOS/Galatica -verify_arch x86_64
cat build/validation/smoke.json
