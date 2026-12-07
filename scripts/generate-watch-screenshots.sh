#!/usr/bin/env bash
#
# Generate reproducible Apple Watch screenshots from a Debug watchOS simulator
# build. Captures light and dark appearance.
#
# Usage:
#   scripts/generate-watch-screenshots.sh --output DIR [--app WATCH_APP] [--language en|de]
#
# --app reuses the watch app already built by the iPhone scheme; omit it to
# build the watch scheme directly.
#
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

output_dir=""
app=""
language="en"
scheme="${CADENCE_WATCH_SCREENSHOT_SCHEME:-Cadence Watch App Watch App}"
LAUNCH_LANGUAGE_ARGS=()

while [ "$#" -gt 0 ]; do
  case "$1" in
    --output) output_dir="$2"; shift 2 ;;
    --app) app="$2"; shift 2 ;;
    --language) language="$2"; shift 2 ;;
    -h|--help) sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
done
test -n "$output_dir"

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
rm -rf "$output_dir"
mkdir -p "$output_dir/light" "$output_dir/dark"

destinations="$(mktemp)"
destinations_err="$(mktemp)"
trap 'rm -f "$destinations" "$destinations_err"' EXIT

# Select a watch simulator from the destinations this Xcode and project can
# actually build for. `simctl list` can show stale devices from runtimes that
# Xcode has no destination for, which then fail the build later.
echo "Inspecting watch simulator destinations for $scheme"
xcodebuild -project Cadence/Cadence.xcodeproj \
  -scheme "$scheme" \
  -showdestinations > "$destinations" 2> "$destinations_err" || {
    cat "$destinations_err" >&2
    exit 1
  }

pick_destination() {
  local name="$1" matches id
  matches="$(grep "platform:watchOS Simulator" "$destinations" \
    | grep "name:$name" \
    | grep 'arch:arm64' || true)"
  if [ -z "$matches" ]; then
    matches="$(grep "platform:watchOS Simulator" "$destinations" | grep "name:$name" || true)"
  fi
  id="$(printf '%s\n' "$matches" \
    | sort -t: -k5,5V \
    | tail -1 \
    | sed -E 's/.*id:([0-9A-F-]+).*/\1/' || true)"
  printf '%s' "$id"
}

watch_udid=""
while IFS= read -r name; do
  [ -z "$name" ] && continue
  watch_udid="$(pick_destination "$name")"
  [ -n "$watch_udid" ] && break
done <<< $'Apple Watch Series 12 (46mm)\nApple Watch Series 11 (46mm)\nApple Watch Series 10 (46mm)'
if [ -z "$watch_udid" ]; then
  watch_udid="$(pick_destination "Apple Watch")"
fi
if [ -z "$watch_udid" ]; then
  echo "No Apple Watch simulator available. Available destinations:" >&2
  cat "$destinations" >&2
  exit 1
fi

boot_device() {
  local id="$1"
  # `simctl bootstatus -b` can wait forever when CoreSimulator wedges on a
  # hosted runner. Run it in the background, cap the wait, and let the build,
  # install, and launch below decide whether the device is usable.
  xcrun simctl boot "$id" 2>/dev/null || true
  xcrun simctl bootstatus "$id" -b >/dev/null 2>&1 &
  local pid=$!
  local waited=0
  while kill -0 "$pid" 2>/dev/null; do
    if [ "$waited" -ge 180 ]; then
      kill "$pid" 2>/dev/null || true
      echo "Simulator $id did not finish booting within 180s; continuing." >&2
      return 0
    fi
    sleep 2
    waited=$((waited + 2))
  done
  wait "$pid" || true
}

echo "Using Apple Watch simulator $watch_udid"
boot_device "$watch_udid"

xcrun simctl spawn "$watch_udid" defaults write .GlobalPreferences AppleLanguages \
  -array "$language" >/dev/null 2>&1 || true
xcrun simctl spawn "$watch_udid" defaults write .GlobalPreferences AppleLocale \
  "$locale" >/dev/null 2>&1 || true
LAUNCH_LANGUAGE_ARGS=(-AppleLanguages "($language)" -AppleLocale "$locale")

if [ -z "$app" ]; then
  derived_data="${CADENCE_WATCH_SCREENSHOT_DERIVED_DATA:-$ROOT/.build/watch-screenshots}"
  echo "Building $scheme for the Watch simulator"
  xcodebuild build \
    -project Cadence/Cadence.xcodeproj \
    -scheme "$scheme" \
    -configuration Debug \
    -destination "platform=watchOS Simulator,id=$watch_udid" \
    -derivedDataPath "$derived_data" \
    CODE_SIGNING_ALLOWED=NO
  app="$(find "$derived_data/Build/Products/Debug-watchsimulator" -maxdepth 2 -type d -name '*.app' | head -1)"
fi
if [ ! -d "$app" ]; then
  echo "No watchOS .app found (looked for ${app:-a watch build product})" >&2
  exit 1
fi
bundle_id="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Info.plist" 2>/dev/null || true)"
if [ -z "$bundle_id" ]; then
  bundle_id="guru.parso.ios-workout-app.watchkitapp"
fi

install_app() {
  xcrun simctl uninstall "$watch_udid" "$bundle_id" >/dev/null 2>&1 || true
  xcrun simctl install "$watch_udid" "$app"
}

capture() {
  local appearance="$1" name="$2" delay="$3"; shift 3
  xcrun simctl terminate "$watch_udid" "$bundle_id" >/dev/null 2>&1 || true
  xcrun simctl launch "$watch_udid" "$bundle_id" -CadenceWatchScreenshotSeed \
    "${LAUNCH_LANGUAGE_ARGS[@]}" "$@" >/dev/null
  sleep "$delay"
  xcrun simctl io "$watch_udid" screenshot "$output_dir/$appearance/watch-$name.png" >/dev/null
  echo "Captured $output_dir/$appearance/watch-$name.png"
}

capture_appearance() {
  local appearance="$1"
  xcrun simctl ui "$watch_udid" appearance "$appearance" 2>/dev/null || true
  capture "$appearance" home 30
  capture "$appearance" cardio 25 -CadenceWatchScreenshotCardio
  # Strength last: it starts a persisted workout that later launches recover.
  capture "$appearance" strength 30 -CadenceWatchScreenshotStrength
}

install_app
xcrun simctl ui "$watch_udid" appearance light 2>/dev/null || true
capture_appearance light
install_app
xcrun simctl ui "$watch_udid" appearance dark 2>/dev/null || true
capture_appearance dark

xcrun simctl terminate "$watch_udid" "$bundle_id" >/dev/null 2>&1 || true
{
  echo "Cadence Watch screenshots"
  echo "Language: $language"
  echo "Generated: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  for file in "$output_dir"/light/*.png "$output_dir"/dark/*.png; do
    [ -e "$file" ] || continue
    printf '%s\t' "${file#"$output_dir"/}"
    sips -g pixelWidth -g pixelHeight "$file" 2>/dev/null \
      | awk '/pixelWidth|pixelHeight/{printf "%s ", $2} END{print ""}'
  done
} > "$output_dir/manifest.txt"
