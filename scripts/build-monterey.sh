#!/bin/bash
# Build, ad-hoc sign and zip the Intel app. Used by both CI services.
set -euo pipefail
cd "$(dirname "$0")/.."
./generate.sh
xcodebuild build -project OpenSidecar.xcodeproj -scheme OpenSidecarMac \
  -configuration Release -derivedDataPath build -destination 'generic/platform=macOS' \
  ARCHS=x86_64 ONLY_ACTIVE_ARCH=NO CODE_SIGN_IDENTITY=- ENABLE_HARDENED_RUNTIME=NO
APP="build/Build/Products/Release/OpenDisplay Monterey.app"
# A requirement on the bundle ID instead of the binary's hash, so macOS keeps
# the Screen Recording permission when a new build is installed.
codesign --force --sign - \
  --requirements '=designated => identifier "local.opendisplay.monterey"' \
  --entitlements Mac/OpenSidecarMac.entitlements "$APP"
codesign --verify --deep --strict "$APP"
lipo -archs "$APP/Contents/MacOS/OpenDisplay Monterey"
plutil -extract LSMinimumSystemVersion raw "$APP/Contents/Info.plist"
ditto -c -k --keepParent "$APP" OpenDisplay-Monterey.zip
