#!/usr/bin/env bash
#
# Generate reproducible Apple Watch screenshots from a Debug watchOS simulator
# build. Captures light and dark appearance.
#
# Usage:
#   scripts/generate-watch-screenshots.sh --output DIR
#
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

output_dir=""
scheme="${CADENCE_WATCH_SCREENSHOT_SCHEME:-Cadence Watch App Watch App}"

while [ "$#" -gt 0 ]; do
  case "$1" in
    --output) output_dir="$2"; shift 2 ;;
    -h|--help) sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
done
test -n "$output_dir"
rm -rf "$output_dir"
mkdir -p "$output_dir/light" "$output_dir/dark"

devices="$(mktemp)"
trap 'rm -f "$devices"' EXIT
xcrun simctl list devices available > "$devices"

pairing="$(python3 - <<'PY'
import json, subprocess

devices = json.loads(subprocess.check_output(["xcrun", "simctl", "list", "-j", "devices"]))["devices"]
watches = []
for runtime, entries in devices.items():
    if "watchOS" not in runtime:
        continue
    for entry in entries:
        if entry.get("isAvailable", True):
            watches.append(entry)

def preference(entry):
    name = entry.get("name", "")
    preferred = ["Ultra", "49mm", "46mm", "45mm", "44mm", "42mm"]
    return (next((i for i, token in enumerate(preferred) if token in name), len(preferred)),
            entry.get("name", ""))

watches.sort(key=preference)
if not watches:
    raise SystemExit(1)

pairs = json.loads(subprocess.check_output(["xcrun", "simctl", "list", "-j", "pairs"]))["pairs"]
def udid(value):
    return value.get("udid") if isinstance(value, dict) else value

for watch in watches:
    for pair in pairs:
        if not isinstance(pair, dict):
            continue
        if udid(pair.get("watch")) == watch["udid"]:
            print(watch["udid"], udid(pair.get("phone")) or "")
            raise SystemExit(0)
print(watches[0]["udid"])
PY
)" || true

watch_udid="$(printf '%s\n' "$pairing" | awk '{print $1}')"
phone_udid="$(printf '%s\n' "$pairing" | awk '{print $2}')"
if [ -z "$watch_udid" ]; then
  echo "No Apple Watch simulator found" >&2
  cat "$devices" >&2
  exit 1
fi

echo "Using Apple Watch simulator $watch_udid (paired phone: ${phone_udid:-none})"
if [ -n "$phone_udid" ]; then
  xcrun simctl boot "$phone_udid" 2>/dev/null || true
  xcrun simctl bootstatus "$phone_udid" -b
fi
xcrun simctl boot "$watch_udid" 2>/dev/null || true
xcrun simctl bootstatus "$watch_udid" -b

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
if [ -z "$app" ]; then
  echo "No watchOS .app found under $derived_data/Build/Products" >&2
  find "$derived_data/Build/Products" -maxdepth 2 -type d -name '*.app' >&2 || true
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
  xcrun simctl launch "$watch_udid" "$bundle_id" -CadenceWatchScreenshotSeed "$@" >/dev/null
  sleep "$delay"
  xcrun simctl io "$watch_udid" screenshot "$output_dir/$appearance/watch-$name.png" >/dev/null
  echo "Captured $output_dir/$appearance/watch-$name.png"
}

capture_appearance() {
  local appearance="$1"
  xcrun simctl ui "$watch_udid" appearance "$appearance" 2>/dev/null || true
  capture "$appearance" home 10
  capture "$appearance" cardio 9 -CadenceWatchScreenshotCardio
  # Strength last: it starts a persisted workout that later launches recover.
  capture "$appearance" strength 9 -CadenceWatchScreenshotStrength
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
  echo "Generated: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  for file in "$output_dir"/light/*.png "$output_dir"/dark/*.png; do
    [ -e "$file" ] || continue
    printf '%s\t' "${file#"$output_dir"/}"
    sips -g pixelWidth -g pixelHeight "$file" 2>/dev/null \
      | awk '/pixelWidth|pixelHeight/{printf "%s ", $2} END{print ""}'
  done
} > "$output_dir/manifest.txt"
