#!/usr/bin/env bash
set -u

run_timeout() {
  local seconds="$1"; shift
  "$@" &
  local pid=$!
  ( sleep "$seconds"; kill -9 "$pid" 2>/dev/null ) &
  local watchdog=$!
  wait "$pid"
  local status=$?
  kill "$watchdog" 2>/dev/null || true
  return "$status"
}

echo "=== runtimes ==="
xcrun simctl list runtimes || true
echo "=== pairs ==="
xcrun simctl list pairs || true
echo "=== watches ==="
xcrun simctl list devices available | grep -i "Apple Watch" || true

if ! xcrun simctl list runtimes | grep -qi "watchOS"; then
  echo "=== download watchOS platform ==="
  sudo xcodebuild -downloadPlatform watchOS || true
  echo "=== runtimes after download ==="
  xcrun simctl list runtimes || true
fi

phone="$(xcrun simctl list devices available | grep -E "iPhone 18 Pro Max" | head -1 | sed -E 's/.*\(([0-9A-F-]+)\).*/\1/' || true)"
watch="$(xcrun simctl list devices available | grep -E "Apple Watch Series.*46mm" | head -1 | sed -E 's/.*\(([0-9A-F-]+)\).*/\1/' || true)"
echo "phone=$phone watch=$watch"

if [ -n "$phone" ]; then
  echo "=== boot phone ==="
  run_timeout 90 xcrun simctl boot "$phone" || true
  sleep 10
  xcrun simctl list devices | grep "$phone" || true
fi
if [ -n "$watch" ]; then
  echo "=== boot watch ==="
  run_timeout 90 xcrun simctl boot "$watch" || true
  sleep 20
  xcrun simctl list devices | grep "$watch" || true
  echo "=== bootstatus watch ==="
  run_timeout 60 xcrun simctl bootstatus "$watch" -b || true
  xcrun simctl list devices | grep "$watch" || true
fi
