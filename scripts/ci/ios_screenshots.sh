#!/bin/bash
# Launches a Debug simulator build with dummy data and photographs each screen.
# usage: ios_screenshots.sh <VetMap.app> <simulator udid> <output dir>
set -euo pipefail
app=${1:?}; device=${2:?}; out=${3:?}
bundle=com.vetmap.app
scale=1
# Intel simulators take about twice as long to reach the first screen.
[ "$(uname -m)" = x86_64 ] && scale=2
raw=$(mktemp -d)
mkdir -p "$out"
xcrun simctl install "$device" "$app"
xcrun simctl privacy "$device" grant location "$bundle" || true
xcrun simctl location "$device" set 22.3200,114.1700 || true
xcrun simctl status_bar "$device" override --time 9:41 --batteryState charged --batteryLevel 100 || true

shot() { # name, seconds to wait, launch arguments...
  local name=$1 wait=$2; shift 2
  xcrun simctl terminate "$device" "$bundle" 2>/dev/null || true
  xcrun simctl launch "$device" "$bundle" -UITestSuppressPrompts -UITestDemoData "$@" >/dev/null
  sleep "$((wait * scale))"
  xcrun simctl io "$device" screenshot "$raw/$name.png" >/dev/null
  if ! xcrun simctl spawn "$device" launchctl list | grep "$bundle" >/dev/null; then
    echo "$name: app is not running (crash?)" >> "$out/problems.txt"
  fi
  sips -Z 1400 -s format jpeg -s formatOptions 80 "$raw/$name.png" --out "$out/$name.jpg" >/dev/null
}

zh=(-AppleLanguages "(zh-Hant)" -AppleLocale zh_HK -hasSeenOnboarding YES)
en=(-AppleLanguages "(en)" -AppleLocale en_HK -hasSeenOnboarding YES)
for mode in light dark; do
  xcrun simctl ui "$device" appearance $mode
  shot "$mode-01-map" 14 "${zh[@]}" -screenshotScreen 01-Map
  shot "$mode-02-clinics" 6 "${zh[@]}" -screenshotScreen 02-Clinics
  shot "$mode-03-detail" 8 "${zh[@]}" -screenshotScreen 03-ClinicDetail
  shot "$mode-04-services" 6 "${zh[@]}" -screenshotScreen 04-Products
  shot "$mode-05-messages" 6 "${zh[@]}" -screenshotScreen 05-Messages
  shot "$mode-06-profile" 6 "${zh[@]}" -screenshotScreen 05-Profile
  shot "$mode-08-urgent" 12 "${zh[@]}" -screenshotScreen 01-Urgent
  shot "$mode-07-onboarding" 6 -UITestShowOnboarding -AppleLanguages "(zh-Hant)" -AppleLocale zh_HK
done
xcrun simctl ui "$device" appearance light
shot "en-01-map" 10 "${en[@]}" -screenshotScreen 01-Map
shot "en-02-clinics" 6 "${en[@]}" -screenshotScreen 02-Clinics
shot "en-06-profile" 6 "${en[@]}" -screenshotScreen 05-Profile
shot "en-03-detail" 8 "${en[@]}" -screenshotScreen 03-ClinicDetail
shot "en-04-services" 6 "${en[@]}" -screenshotScreen 04-Products
shot "en-05-messages" 6 "${en[@]}" -screenshotScreen 05-Messages
shot "en-07-onboarding" 6 -UITestShowOnboarding -AppleLanguages "(en)" -AppleLocale en_HK
shot "hans-02-clinics" 6 -AppleLanguages "(zh-Hans)" -AppleLocale zh_HK -hasSeenOnboarding YES -screenshotScreen 02-Clinics
# The system setting also reaches sheets, unlike the app's own test override.
xcrun simctl ui "$device" content_size accessibility-extra-extra-extra-large
shot "ax-01-map" 10 "${zh[@]}" -screenshotScreen 01-Map
shot "ax-08-urgent" 12 "${zh[@]}" -screenshotScreen 01-Urgent
shot "ax-02-clinics" 6 "${zh[@]}" -screenshotScreen 02-Clinics
shot "ax-03-detail" 8 "${zh[@]}" -screenshotScreen 03-ClinicDetail
shot "ax-06-profile" 6 "${zh[@]}" -screenshotScreen 05-Profile
shot "ax-05-messages" 6 "${zh[@]}" -screenshotScreen 05-Messages
xcrun simctl ui "$device" content_size large
