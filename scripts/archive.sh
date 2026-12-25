#!/bin/bash
set -e

echo "🏥 VetMap — Archive & Export for TestFlight"
echo "============================================"

PROJECT="VetMap.xcodeproj"
SCHEME="VetMap"
ARCHIVE_PATH="./build/VetMap.xcarchive"
EXPORT_PATH="./build/VetMap-Export"
EXPORT_PLIST="./scripts/ExportOptions.plist"
DEVELOPMENT_TEAM="${DEVELOPMENT_TEAM:-637V678N3Q}"
CODE_SIGN_STYLE="${CODE_SIGN_STYLE:-Automatic}"
UPLOAD_TO_TESTFLIGHT="${UPLOAD_TO_TESTFLIGHT:-1}"

# 1. Clean
echo "1/4 Cleaning..."
xcodebuild clean -project "$PROJECT" -scheme "$SCHEME" -quiet

# 2. Archive
echo "2/4 Archiving..."
xcodebuild archive \
    -project "$PROJECT" \
    -scheme "$SCHEME" \
    -archivePath "$ARCHIVE_PATH" \
    -destination 'generic/platform=iOS' \
    DEVELOPMENT_TEAM="$DEVELOPMENT_TEAM" \
    CODE_SIGN_STYLE="$CODE_SIGN_STYLE"

# 3. Export
echo "3/4 Exporting IPA..."
xcodebuild -exportArchive \
    -archivePath "$ARCHIVE_PATH" \
    -exportPath "$EXPORT_PATH" \
    -exportOptionsPlist "$EXPORT_PLIST"

if [[ "$UPLOAD_TO_TESTFLIGHT" == "1" ]]; then
    if [[ -z "${APPSTORE_API_KEY_ID:-}" || -z "${APPSTORE_ISSUER_ID:-}" ]]; then
        echo "Missing APPSTORE_API_KEY_ID or APPSTORE_ISSUER_ID. Set UPLOAD_TO_TESTFLIGHT=0 to export only."
        exit 1
    fi

    # 4. Upload to TestFlight
    echo "4/4 Uploading to TestFlight..."
    xcrun altool --upload-app \
        -f "$EXPORT_PATH/VetMap.ipa" \
        -t ios \
        --apiKey "$APPSTORE_API_KEY_ID" \
        --apiIssuer "$APPSTORE_ISSUER_ID"
else
    echo "4/4 Skipping TestFlight upload (UPLOAD_TO_TESTFLIGHT=0)."
fi

echo "✅ Done! Check TestFlight in App Store Connect."
