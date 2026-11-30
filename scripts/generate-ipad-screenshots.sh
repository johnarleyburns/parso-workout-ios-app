#!/usr/bin/env bash
#
# Generate reproducible iPhone or iPad screenshots from a Debug simulator build.
#
# The app accepts DEBUG-only launch arguments used here:
#   -CadenceScreenshotSeed
#   -CadenceScreenshotSettings
#   -CadenceScreenshotEquipment
#   -CadenceScreenshotProgress
#   -CadenceScreenshotFind
#   -CadenceScreenshotPurchaseAttempt
#
# Usage:
#   scripts/generate-ipad-screenshots.sh --device ipad|iphone --output DIR
#
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

device="ipad"
output_dir=""
bundle_id="guru.parso.ios-workout-app"

usage() {
  sed -n '2,16p' "$0" | sed 's/^# \{0,1\}//'
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --device) device="$2"; shift 2 ;;
    --output) output_dir="$2"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "unknown argument: $1" >&2; usage >&2; exit 2 ;;
  esac
done

case "$device" in
  ipad) label="iPad"; prefix="ipad" ;;
  iphone) label="iPhone"; prefix="iphone" ;;
  *) echo "--device must be ipad or iphone" >&2; exit 2 ;;
esac

test -n "$output_dir"
mkdir -p "$output_dir"
find "$output_dir" -maxdepth 1 -name '*.png' -delete
derived_data="${CADENCE_SCREENSHOT_DERIVED_DATA:-$ROOT/.build/${device}-screenshots}"

destinations="$(mktemp)"
trap 'rm -f "$destinations" "$destinations.err"' EXIT

xcodebuild \
  -project Cadence/Cadence.xcodeproj \
  -scheme Cadence \
  -showdestinations > "$destinations" 2> "$destinations.err" || {
    cat "$destinations.err" >&2
    exit 1
  }

pick_destination() {
  local needle="$1" matches id
  matches="$(grep "platform:iOS Simulator" "$destinations" | grep "name:$needle" || true)"
  id="$(printf '%s\n' "$matches" \
    | sort -t: -k5,5V \
    | tail -1 \
    | sed -E 's/.*id:([0-9A-F-]+).*/\1/' || true)"
  printf '%s' "$id"
}

if [ "$device" = "iphone" ]; then
  preferred=$'iPhone 18 Pro Max\niPhone 17 Pro Max\niPhone 16 Pro Max\niPhone 17'
else
  preferred=$'iPad Pro 13-inch (M5)\niPad Pro 13-inch (M4)\niPad Pro 13-inch\niPad Pro 12.9-inch (6th generation)'
fi

udid=""
while IFS= read -r name; do
  [ -z "$name" ] && continue
  udid="$(pick_destination "$name")"
  [ -n "$udid" ] && break
done <<< "$preferred"
if [ -z "$udid" ]; then
  echo "No $label simulator found. Available destinations:" >&2
  cat "$destinations" >&2
  exit 1
fi

echo "Using $label simulator $udid"
xcrun simctl boot "$udid" 2>/dev/null || true
xcrun simctl bootstatus "$udid" -b >/dev/null 2>&1 || true
xcrun simctl ui "$udid" appearance light 2>/dev/null || true
xcrun simctl status_bar "$udid" override \
  --time "9:41" \
  --batteryState charged \
  --batteryLevel 100 \
  --wifiBars 3 \
  --cellularBars 4 2>/dev/null || true

echo "Building Cadence for the $label simulator"
xcodebuild build \
  -project Cadence/Cadence.xcodeproj \
  -scheme Cadence \
  -configuration Debug \
  -destination "platform=iOS Simulator,id=$udid" \
  -derivedDataPath "$derived_data" \
  CODE_SIGNING_ALLOWED=NO

app="$(find "$derived_data/Build/Products/Debug-iphonesimulator" -maxdepth 1 -type d -name 'Cadence.app' | head -1)"
test -n "$app"
xcrun simctl uninstall "$udid" "$bundle_id" >/dev/null 2>&1 || true
xcrun simctl install "$udid" "$app"

capture() {
  local name="$1" delay="$2"; shift 2
  xcrun simctl terminate "$udid" "$bundle_id" >/dev/null 2>&1 || true
  xcrun simctl launch "$udid" "$bundle_id" -CadenceScreenshotSeed "$@" >/dev/null
  sleep "$delay"
  xcrun simctl io "$udid" screenshot "$output_dir/$prefix-$name.png" >/dev/null
  echo "Captured $output_dir/$prefix-$name.png"
}

if [ "$device" = "iphone" ]; then
  capture settings 6 -CadenceScreenshotSettings
  capture support-purchase 10 \
    -CadenceScreenshotSettings -CadenceScreenshotPurchaseAttempt
else
  capture home 14
  capture settings 6 -CadenceScreenshotSettings
  capture equipment 6 -CadenceScreenshotEquipment
  capture progress 6 -CadenceScreenshotProgress
  capture find 6 -CadenceScreenshotFind
fi

xcrun simctl terminate "$udid" "$bundle_id" >/dev/null 2>&1 || true
{
  echo "Cadence $label screenshots"
  echo "Generated: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  for file in "$output_dir"/*.png; do
    printf '%s\t' "$(basename "$file")"
    sips -g pixelWidth -g pixelHeight "$file" 2>/dev/null \
      | awk '/pixelWidth|pixelHeight/{printf "%s ", $2} END{print ""}'
  done
} > "$output_dir/manifest.txt"
