#!/bin/bash
# Records the simulator while the motion tour UI tests run, with and without Reduce Motion.
# usage: ios_motion.sh <simulator udid> <output dir>
set -uo pipefail
device=${1:?}; out=${2:?}
bundle=com.vetmap.app
raw=$(mktemp -d)
mkdir -p "$out"
xcrun simctl privacy "$device" grant location "$bundle" || true
result=0
for test in testMotionTour testMotionTourReduced; do
  xcrun simctl io "$device" recordVideo --codec h264 --force "$raw/$test.mp4" &
  recorder=$!
  xcodebuild test-without-building -project VetMap.xcodeproj -scheme VetMap \
    -destination "id=$device" -derivedDataPath dd -clonedSourcePackagesDirPath spm \
    -only-testing:"VetMapScreenshotUITests/VetMapScreenshotUITests/$test" || result=1
  # simctl only finishes the file when interrupted.
  kill -INT "$recorder"
  wait "$recorder"
  avconvert --preset Preset960x540 --source "$raw/$test.mp4" --output "$out/$test.mp4" --replace || result=1
done
exit "$result"
