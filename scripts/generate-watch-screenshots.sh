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

devices="$(mktemp)"
trap 'rm -f "$devices"' EXIT
xcrun simctl list devices available > "$devices"

pick_device() {
  local pattern="$1" fallback="$2" udid
  udid="$(grep -E "$pattern" "$devices" | head -1 | sed -E 's/.*\(([0-9A-F-]+)\).*/\1/' || true)"
  if [ -z "$udid" ] && [ -n "$fallback" ]; then
    udid="$(grep -E "$fallback" "$devices" | head -1 | sed -E 's/.*\(([0-9A-F-]+)\).*/\1/' || true)"
  fi
  printf '%s' "$udid"
}

pairing="$(python3 - <<'PY'
import re
import subprocess

text = subprocess.check_output(["xcrun", "simctl", "list", "pairs"],
                               text=True, errors="replace")
udid = re.compile(r"[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12}")
watch = None
pairs = []
for line in text.splitlines():
    stripped = line.strip()
    if stripped.startswith("Watch:"):
        match = udid.search(line)
        watch = (match.group(0), line) if match else None
    elif stripped.startswith("Phone:") and watch:
        match = udid.search(line)
        if match:
            pairs.append((watch[0], match.group(0), watch[1]))
        watch = None

def preference(pair):
    name = pair[2]
    return (0 if "Series" in name else 1,
            0 if "46mm" in name else 1,
            0 if "Ultra" in name else 1,
            0 if "49mm" in name else 1)

pairs.sort(key=preference)
if pairs:
    print(pairs[0][0], pairs[0][1])
PY
)" || true

watch_udid="$(printf '%s\n' "$pairing" | awk '{print $1}')"
phone_udid="$(printf '%s\n' "$pairing" | awk '{print $2}')"
if [ -z "$watch_udid" ]; then
  watch_udid="$(pick_device "Apple Watch Series.*46mm" "Apple Watch Ultra.*49mm")"
fi
if [ -z "$watch_udid" ]; then
  watch_udid="$(pick_device "Apple Watch" "")"
fi
if [ -z "$phone_udid" ]; then
  phone_udid="$(pick_device "iPhone 18 Pro Max.*Shutdown" "iPhone")"
fi
if [ -z "$watch_udid" ]; then
  echo "No Apple Watch simulator found" >&2
  cat "$devices" >&2
  exit 1
fi

wait_booted() {
  local id="$1" seconds="${2:-240}"
  local i
  for i in $(seq 1 "$seconds"); do
    if xcrun simctl list devices | grep -q "($id) (Booted)"; then
      return 0
    fi
    sleep 1
  done
  return 1
}

boot_device() {
  local id="$1"
  # `simctl boot` can block for several minutes on a first watch boot. Start
  # it in the background, stop waiting on the CLI after 90 s, then poll state.
  xcrun simctl boot "$id" 2>/dev/null &
  local pid=$!
  ( sleep 90; kill -9 "$pid" 2>/dev/null ) &
  local watchdog=$!
  wait "$pid" || true
  kill "$watchdog" 2>/dev/null || true
}

echo "Using Apple Watch simulator $watch_udid (paired phone: ${phone_udid:-none})"
open -a Simulator 2>/dev/null || true
if [ -n "$phone_udid" ]; then
  boot_device "$phone_udid"
  wait_booted "$phone_udid" 600 || true
fi
boot_device "$watch_udid"
if ! wait_booted "$watch_udid" 600; then
  echo "Apple Watch simulator did not reach Booted state" >&2
  xcrun simctl list devices >&2
  exit 1
fi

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
