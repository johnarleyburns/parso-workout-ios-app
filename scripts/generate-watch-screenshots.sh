#!/usr/bin/env bash
#
# Generate reproducible Apple Watch screenshots from a Debug watchOS simulator
# build. Captures light and dark appearance.
#
# Usage:
#   scripts/generate-watch-screenshots.sh --output DIR [--app WATCH_APP] [--language en|de]
#                                          [--appearance both|light|dark]
#
# --app reuses the watch app already built by the iPhone scheme; omit it to
# build the watch scheme directly.
#
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
CATALOG_SWIFT="$ROOT/Cadence/Cadence Watch App Watch App/WatchScreenshotCatalog.swift"

output_dir=""
app=""
language="en"
appearance_mode="both"
scheme="${CADENCE_WATCH_SCREENSHOT_SCHEME:-Cadence Watch App Watch App}"
LAUNCH_LANGUAGE_ARGS=()

while [ "$#" -gt 0 ]; do
  case "$1" in
    --output) output_dir="$2"; shift 2 ;;
    --app) app="$2"; shift 2 ;;
    --language) language="$2"; shift 2 ;;
    --appearance) appearance_mode="$2"; shift 2 ;;
    -h|--help) sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
done
test -n "$output_dir"
case "$appearance_mode" in
  both|light|dark) ;;
  *) echo "--appearance must be both, light, or dark" >&2; exit 2 ;;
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

watch_data_container() {
  local container="" tries=0
  while [ "$tries" -lt 30 ]; do
    container="$(xcrun simctl get_app_container "$watch_udid" "$bundle_id" data 2>/dev/null || true)"
    [ -n "$container" ] && { printf '%s' "$container"; return 0; }
    sleep 1
    tries=$((tries + 1))
  done
  return 1
}

# Walk every SwiftUI screen in WatchScreenshotCatalog.swift in one launch.
# The app writes PREPARING:<name> / READY:<name> into its Documents folder and
# waits for ACK:<name>, so each screenshot is matched to the source view name
# and captured only after SwiftUI has mounted it. Nothing here is a mock.
capture_interface() {
  local appearance="$1"
  local dir="$output_dir/$appearance/full"
  local container state raw tries ready
  mkdir -p "$dir"
  if [ ! -f "$CATALOG_SWIFT" ]; then
    echo "Missing Watch screenshot catalogue: $CATALOG_SWIFT" >&2
    return 1
  fi
  container="$(watch_data_container)" || {
    echo "Could not locate Watch app data container for $bundle_id" >&2
    return 1
  }
  mkdir -p "$container/Documents"
  state="$container/Documents/watch-screenshot-catalog.txt"
  # watchOS returns the system face after ~2 minutes without wrist activity.
  # A single launch cannot walk all 114 screens, so capture bounded chunks,
  # each from a fresh launch that resets the frontmost timeout.
  local chunk_size=12
  local -a screens=()
  local raw
  while IFS= read -r raw; do
    [ -n "$raw" ] && screens+=("$raw")
  done < <(grep -oE 'case [A-Za-z0-9]+ = "[A-Za-z0-9]+"' "$CATALOG_SWIFT" \
    | sed -E 's/.*= "([^"]+)"/\1/' \
    | { if [ -n "${CADENCE_WATCH_SCREENSHOT_FILTER:-}" ]; then grep -E "$CADENCE_WATCH_SCREENSHOT_FILTER"; else cat; fi; })
  if [ "${#screens[@]}" -eq 0 ]; then
    echo "No Watch catalogue screens matched" >&2
    return 1
  fi
  local index=0
  while [ "$index" -lt "${#screens[@]}" ]; do
    local filter="^("
    local first=1
    local chunk=()
    local i=0
    while [ "$i" -lt "$chunk_size" ] && [ $((index + i)) -lt "${#screens[@]}" ]; do
      local name="${screens[$((index + i))]}"
      chunk+=("$name")
      if [ "$first" -eq 1 ]; then
        first=0
      else
        filter="$filter|"
      fi
      filter="$filter$name"
      i=$((i + 1))
    done
    filter="$filter)$"
    rm -f "$state"
    xcrun simctl terminate "$watch_udid" "$bundle_id" >/dev/null 2>&1 || true
    xcrun simctl launch "$watch_udid" "$bundle_id" \
      -CadenceWatchScreenshotSeed -CadenceWatchScreenshotCatalog \
      -CadenceWatchScreenshotFilter "$filter" "${LAUNCH_LANGUAGE_ARGS[@]}" >/dev/null
    for raw in "${chunk[@]}"; do
      tries=0
      ready=0
      while [ "$tries" -lt 480 ]; do
        if [ -f "$state" ] && [ "$(cat "$state" 2>/dev/null || true)" = "READY:$raw" ]; then
          ready=1
          break
        fi
        sleep 0.5
        tries=$((tries + 1))
      done
      if [ "$ready" -ne 1 ]; then
        echo "Timed out waiting for catalogue screen $raw" >&2
        return 1
      fi
      # Let async screen loads (history, mirror suggestion) settle before capture.
      sleep 3
      xcrun simctl io "$watch_udid" screenshot "$dir/$raw.png" >/dev/null
      echo "Captured $dir/$raw.png"
      printf 'ACK:%s' "$raw" > "$state"
    done
    index=$((index + chunk_size))
  done
  xcrun simctl terminate "$watch_udid" "$bundle_id" >/dev/null 2>&1 || true
}

capture_best() {
  local appearance="$1" name="$2" delays="$3"; shift 3
  local tmp="$output_dir/.watch-$name.png"
  local elapsed=0 delay size best_size=0
  xcrun simctl terminate "$watch_udid" "$bundle_id" >/dev/null 2>&1 || true
  xcrun simctl launch "$watch_udid" "$bundle_id" -CadenceWatchScreenshotSeed \
    "${LAUNCH_LANGUAGE_ARGS[@]}" "$@" >/dev/null
  for delay in $delays; do
    if [ "$delay" -gt "$elapsed" ]; then
      sleep $((delay - elapsed))
      elapsed="$delay"
    fi
    xcrun simctl io "$watch_udid" screenshot "$tmp" >/dev/null
    size="$(wc -c < "$tmp" | tr -d ' ')"
    # A splash or Always-On frame is mostly black and compresses much smaller
    # than the fully rendered app. Keep the richest frame from this launch.
    if [ "$size" -gt "$best_size" ]; then
      best_size="$size"
      cp "$tmp" "$output_dir/$appearance/watch-$name.png"
    fi
  done
  rm -f "$tmp"
  echo "Captured $output_dir/$appearance/watch-$name.png (${best_size} bytes)"
}

prewarm() {
  # The first launch seeds SwiftData and builds the library; doing it before
  # the timed captures keeps each marketing frame inside the screen-on window.
  xcrun simctl launch "$watch_udid" "$bundle_id" -CadenceWatchScreenshotSeed \
    "${LAUNCH_LANGUAGE_ARGS[@]}" >/dev/null
  sleep 45
  xcrun simctl terminate "$watch_udid" "$bundle_id" >/dev/null 2>&1 || true
}

prewarm_route() {
  # Load a navigation destination once before the timed capture. The Watch
  # simulator is slow on hosted runners and a first push can still be on the
  # launch splash when the screen-on window closes.
  xcrun simctl launch "$watch_udid" "$bundle_id" -CadenceWatchScreenshotSeed \
    "${LAUNCH_LANGUAGE_ARGS[@]}" "$@" >/dev/null
  # The first strength/rest push on a hosted Watch simulator can spend a long
  # time behind the launch screen while SwiftData warms up. Give it enough
  # runway that the real UI is already rendered when the timed capture starts.
  sleep 40
  xcrun simctl terminate "$watch_udid" "$bundle_id" >/dev/null 2>&1 || true
}

capture_last() {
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
  # Walk the interface catalogue first from a fresh install. Marketing captures
  # launch and persist live workouts; leaving that state behind made the later
  # catalogue launch stall before WatchStrengthPreview on CI.
  install_app
  capture_interface "$appearance"
  if [ "${CADENCE_WATCH_SCREENSHOT_SKIP_MARKETING:-0}" != "1" ]; then
    install_app
    prewarm
    capture_best "$appearance" home "6 9 12"
    prewarm_route -CadenceWatchScreenshotHowTo
    capture_last "$appearance" howto 10 -CadenceWatchScreenshotHowTo
    capture_best "$appearance" cardio "8 12 16" -CadenceWatchScreenshotCardio
    capture_best "$appearance" intervals "8 12 16" -CadenceWatchScreenshotIntervals
    prewarm_route -CadenceWatchScreenshotStrength
    # Strength starts a persisted workout that later launches recover. The
    # workout keeps the screen awake, so the extra wait is safe on a cold
    # light-appearance launch.
    capture_best "$appearance" strength "12 20 30 45 60" -CadenceWatchScreenshotStrength
    prewarm_route -CadenceWatchScreenshotRest
    # Rest is the website's new frame: log the first set of a Quick Lift, then
    # show the real draining-ring rest screen.
    capture_best "$appearance" rest "12 20 30 45 60" -CadenceWatchScreenshotRest
  fi
}

install_app
if [ "$appearance_mode" != "dark" ]; then
  xcrun simctl ui "$watch_udid" appearance light 2>/dev/null || true
  capture_appearance light
  install_app
fi
if [ "$appearance_mode" != "light" ]; then
  xcrun simctl ui "$watch_udid" appearance dark 2>/dev/null || true
  capture_appearance dark
fi

xcrun simctl terminate "$watch_udid" "$bundle_id" >/dev/null 2>&1 || true
{
  echo "Cadence Watch screenshots"
  echo "Language: $language"
  echo "Generated: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  for file in "$output_dir"/light/*.png "$output_dir"/dark/*.png \
              "$output_dir"/light/full/*.png "$output_dir"/dark/full/*.png; do
    [ -e "$file" ] || continue
    printf '%s\t' "${file#"$output_dir"/}"
    sips -g pixelWidth -g pixelHeight "$file" 2>/dev/null \
      | awk '/pixelWidth|pixelHeight/{printf "%s ", $2} END{print ""}'
  done
} > "$output_dir/manifest.txt"
