#!/usr/bin/env bash
#
# Generate reproducible iPhone or iPad screenshots from a Debug simulator build.
# By default every screen is captured in both light and dark appearance;
# --appearance narrows a refresh to one theme.
#
# The app accepts DEBUG-only launch arguments used here:
#   -CadenceScreenshotSeed
#   -CadenceScreenshotSettings
#   -CadenceScreenshotEquipment
#   -CadenceScreenshotProgress
#   -CadenceScreenshotFind
#   -CadenceScreenshotPrograms
#   -CadenceScreenshotCoach
#   -CadenceScreenshotWorkout
#   -CadenceScreenshotPurchaseAttempt
#
# Usage:
#   scripts/generate-ipad-screenshots.sh --device ipad|iphone --output DIR [--language en|de]
#                                        [--appearance both|light|dark]
#
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

device="ipad"
output_dir=""
language="en"
appearance_mode="both"
bundle_id="guru.parso.ios-workout-app"
LAUNCH_LANGUAGE_ARGS=()

usage() {
  sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --device) device="$2"; shift 2 ;;
    --output) output_dir="$2"; shift 2 ;;
    --language) language="$2"; shift 2 ;;
    --appearance) appearance_mode="$2"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "unknown argument: $1" >&2; usage >&2; exit 2 ;;
  esac
done

case "$appearance_mode" in
  both|light|dark) ;;
  *) echo "--appearance must be both, light, or dark" >&2; exit 2 ;;
esac

case "$device" in
  ipad) label="iPad"; prefix="ipad" ;;
  iphone) label="iPhone"; prefix="iphone" ;;
  *) echo "--device must be ipad or iphone" >&2; exit 2 ;;
esac

case "$language" in
  en) locale="en_US" ;;
  de) locale="de_DE" ;;
  zh-Hans) locale="zh_CN" ;;
  zh-Hant) locale="zh_TW" ;;
  es) locale="es_ES" ;;
  fr) locale="fr_FR" ;;
  nl) locale="nl_NL" ;;
  pt-BR) locale="pt_BR" ;;
  en-GB) locale="en_GB" ;;
  *) echo "unsupported --language: $language" >&2; exit 2 ;;
esac

test -n "$output_dir"
rm -rf "$output_dir"
mkdir -p "$output_dir/light" "$output_dir/dark"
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

echo "Using $label simulator $udid ($language)"
xcrun simctl boot "$udid" 2>/dev/null || true
xcrun simctl bootstatus "$udid" -b >/dev/null 2>&1 || true
xcrun simctl spawn "$udid" defaults write .GlobalPreferences AppleLanguages \
  -array "$language" >/dev/null 2>&1 || true
xcrun simctl spawn "$udid" defaults write .GlobalPreferences AppleLocale \
  "$locale" >/dev/null 2>&1 || true
LAUNCH_LANGUAGE_ARGS=(-AppleLanguages "($language)" -AppleLocale "$locale")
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
  local appearance="$1" name="$2" delay="$3"; shift 3
  xcrun simctl terminate "$udid" "$bundle_id" >/dev/null 2>&1 || true
  xcrun simctl launch "$udid" "$bundle_id" -CadenceScreenshotSeed \
    "${LAUNCH_LANGUAGE_ARGS[@]}" "$@" >/dev/null
  sleep "$delay"
  xcrun simctl io "$udid" screenshot "$output_dir/$appearance/$prefix-$name.png" >/dev/null
  echo "Captured $output_dir/$appearance/$prefix-$name.png"
}

capture_appearance() {
  local appearance="$1"
  xcrun simctl ui "$udid" appearance "$appearance" 2>/dev/null || true
  # First launch seeds; later launches reuse the same store.
  capture "$appearance" home 14
  capture "$appearance" progress 14 -CadenceScreenshotProgress -CadenceScreenshotNoCoachSays
  capture "$appearance" programs 14 -CadenceScreenshotPrograms
  capture "$appearance" settings 10 -CadenceScreenshotSettings
  capture "$appearance" equipment 10 -CadenceScreenshotEquipment
  capture "$appearance" find 10 -CadenceScreenshotFind
  capture "$appearance" howto 12 -CadenceScreenshotExerciseHowTo
  capture "$appearance" muscles 12 -CadenceScreenshotExerciseMuscles
  # The live-session capture starts/persists an active workout; keep it last so
  # later relaunches don't recover it over Progress/Coach/Settings.
  capture "$appearance" workout 9 -CadenceScreenshotWorkout -CadenceScreenshotNoCoachMark
}

# Reinstall once per appearance so launch-time seeding is deterministic.
light_appearance() { xcrun simctl ui "$udid" appearance light 2>/dev/null || true; }
dark_appearance() { xcrun simctl ui "$udid" appearance dark 2>/dev/null || true; }

if [ "$appearance_mode" != "dark" ]; then
  light_appearance
  capture_appearance light
  xcrun simctl terminate "$udid" "$bundle_id" >/dev/null 2>&1 || true
  xcrun simctl uninstall "$udid" "$bundle_id" >/dev/null 2>&1 || true
  xcrun simctl install "$udid" "$app"
fi
if [ "$appearance_mode" != "light" ]; then
  dark_appearance
  capture_appearance dark
fi

xcrun simctl terminate "$udid" "$bundle_id" >/dev/null 2>&1 || true
{
  echo "Cadence $label screenshots"
  echo "Language: $language"
  echo "Generated: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  for file in "$output_dir"/light/*.png "$output_dir"/dark/*.png; do
    [ -e "$file" ] || continue
    printf '%s\t' "${file#"$output_dir"/}"
    sips -g pixelWidth -g pixelHeight "$file" 2>/dev/null \
      | awk '/pixelWidth|pixelHeight/{printf "%s ", $2} END{print ""}'
  done
} > "$output_dir/manifest.txt"
