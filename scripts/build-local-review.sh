#!/bin/bash
# Build a separate, device-only test app without modifying the production target.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
scratch=$(mktemp -d "${TMPDIR:-/tmp}/AiteReview.XXXXXXXX")
trap 'rm -rf -- "$scratch"' EXIT
git archive HEAD Aite Aite.xcodeproj AiteTests AiteUITests Packages | tar -x -C "$scratch"
cd "$scratch"
sed -i '' -e '/CODE_SIGN_ENTITLEMENTS =/d' -e '/INFOPLIST_FILE = Aite.xcodeproj/d' \
    -e 's/PRODUCT_BUNDLE_IDENTIFIER = mx.andar.Aite;/PRODUCT_BUNDLE_IDENTIFIER = mx.andar.Aite.LocalReview;\
                INFOPLIST_KEY_CFBundleDisplayName = "Aite Local";\
                SWIFT_ACTIVE_COMPILATION_CONDITIONS = "$(inherited) AITE_LOCAL_ONLY";/' Aite.xcodeproj/project.pbxproj
project=Aite.xcodeproj/project.pbxproj
test "$(grep -c 'PRODUCT_BUNDLE_IDENTIFIER = mx.andar.Aite.LocalReview;' "$project")" = 2
test "$(grep -c 'AITE_LOCAL_ONLY' "$project")" = 2
if grep -q 'CODE_SIGN_ENTITLEMENTS' "$project"; then exit 1; fi
output=${AITE_REVIEW_DERIVED_DATA:-"$HOME/Library/Developer/Xcode/DerivedData/AiteLocalReview"}
xcodebuild -quiet -scheme Aite -configuration Debug -destination 'generic/platform=iOS' \
    -derivedDataPath "$output" -allowProvisioningUpdates build
app="$output/Build/Products/Debug-iphoneos/Aite.app"
test "$(plutil -extract CFBundleIdentifier raw "$app/Info.plist")" = mx.andar.Aite.LocalReview
printf '%s\n' "$app"
