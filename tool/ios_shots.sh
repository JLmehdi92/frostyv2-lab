#!/bin/bash
set -u

app="$1"
out="$2"
bundle=app.onset
mkdir -p "$out"

pick() {
  xcrun simctl list devices available -j | python3 -c '
import json, sys
kind = sys.argv[1]
found = [
    (runtime, d["name"], d["udid"])
    for runtime, devices in json.load(sys.stdin)["devices"].items()
    if "iOS" in runtime
    for d in devices
    if d["name"].startswith(kind)
]
found.sort(key=lambda d: (d[0], "Pro" in d[1], d[1]))
print(found[-1][2] if found else "")
' "$1"
}

run() {
  local kind="$1" udid
  udid="$(pick "$2")"
  if [ -z "$udid" ]; then
    echo "::warning::No $2 simulator"
    return
  fi
  local dir="$out/$kind"
  mkdir -p "$dir"
  shot() { xcrun simctl io "$udid" screenshot --type=jpeg "$dir/$1.jpg" >/dev/null 2>&1; }

  local approvals="$HOME/Library/Developer/CoreSimulator/Devices/$udid/data/Library/Preferences/com.apple.launchservices.schemeapproval.plist"
  mkdir -p "$(dirname "$approvals")"
  /usr/libexec/PlistBuddy \
    -c "Add :com.apple.CoreSimulator.CoreSimulatorBridge-->twitch string $bundle" \
    "$approvals"

  xcrun simctl boot "$udid"
  xcrun simctl bootstatus "$udid" -b >/dev/null
  xcrun simctl ui "$udid" appearance dark
  xcrun simctl install "$udid" "$app"
  xcrun simctl spawn "$udid" log stream --style compact \
    --predicate 'process == "Runner"' > "$dir/system.log" 2>/dev/null &
  local log=$!

  xcrun simctl launch "$udid" "$bundle"
  sleep 25
  shot first-launch
  xcrun simctl terminate "$udid" "$bundle"
  sleep 2
  xcrun simctl io "$udid" recordVideo --codec h264 --force "$dir/launch.mp4" &
  local film=$!
  sleep 3
  xcrun simctl launch "$udid" "$bundle"
  sleep 18
  kill -INT "$film"
  wait "$film"
  shot home

  for link in $LINKS; do
    local name
    name="$(echo "$link" | tr -c 'a-zA-Z0-9\n' '-')"
    xcrun simctl openurl "$udid" "$link"
    sleep 10
    shot "$name-10s"
    sleep 15
    shot "$name-25s"
    xcrun simctl launch "$udid" com.apple.Preferences
    sleep 6
    shot "$name-away"
    xcrun simctl launch "$udid" "$bundle"
    sleep 6
    shot "$name-back"
  done

  kill "$log"
  xcrun simctl shutdown "$udid"
}

run iphone "iPhone"
run ipad "iPad Pro"
