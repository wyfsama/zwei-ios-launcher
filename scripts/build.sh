#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-or-later
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
OUT="$ROOT/dist"
mkdir -p "$OUT"
cd "$WORK"
git clone --branch v2.0.1 --depth 1 --recurse-submodules --shallow-submodules https://github.com/hrydgard/ppsspp.git source
python3 "$ROOT/scripts/apply.py" source
cd source
mkdir -p build-ios
printf 'const char *PPSSPP_GIT_VERSION = "v2.0.1";\n#define PPSSPP_GIT_VERSION_NO_UPDATE 1\n' > build-ios/git-version.cpp
cmake -S . -B build-ios -G Xcode -DCMAKE_TOOLCHAIN_FILE=cmake/Toolchains/ios.cmake -DIOS_PLATFORM=OS -DIOS_APP_STORE=ON -DUSE_IAP=OFF -DHEADLESS=OFF -DGOLD=OFF
xcodebuild -project build-ios/PPSSPP.xcodeproj -scheme PPSSPP -sdk iphoneos -configuration Release -archivePath "$WORK/PPSSPP.xcarchive" CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=NO archive
APP="$WORK/PPSSPP.xcarchive/Products/Applications/PPSSPP.app"
test -f "$APP/PPSSPP"
test "$(plutil -extract CFBundleIdentifier raw "$APP/Info.plist")" = org.personal.zwei.psp
test "$(plutil -extract CFBundleDisplayName raw "$APP/Info.plist")" = "Zwei Offline"
lipo -verify_arch arm64 "$APP/PPSSPP"
mkdir -p "$WORK/package/Payload"
ditto "$APP" "$WORK/package/Payload/PPSSPP.app"
cp LICENSE.TXT "$WORK/package/Payload/PPSSPP.app/PPSSPP-LICENSE.txt"
(cd "$WORK/package" && zip -qry "$OUT/Zwei-Offline-unsigned.ipa" Payload)
python3 "$ROOT/scripts/verify_ipa.py" "$OUT/Zwei-Offline-unsigned.ipa"
# Complete corresponding source, including submodules and the build recipe.
mkdir -p "$WORK/source/LocalLauncher"
cp -R "$ROOT/scripts" "$ROOT/README.md" "$ROOT/.github" "$WORK/source/LocalLauncher/"
(cd "$WORK" && tar --exclude=.git --exclude=build-ios -cJf "$OUT/PPSSPP-Zwei-corresponding-source.tar.xz" source)
(cd "$OUT" && shasum -a 256 *.ipa *.tar.xz > SHA256SUMS)
