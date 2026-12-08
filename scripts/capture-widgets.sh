#!/bin/sh
# Captures the widget faces from the debug gallery (-demo -demo-widgets <page>) on an iOS 26 simulator into
# .impeccable/review/widgets/, headless: simctl only. The Mac is never touched (its faces come from
# AppTests/WidgetFaceRenderTests.swift). Run from the repo root.
# PHONE=<udid> picks the simulator (default: the first available iPhone 17 Pro). THEMES and PAGES narrow the set.
PHONE=${PHONE:-$(xcrun simctl list devices available | grep -m1 'iPhone 17 Pro (' | sed -E 's/.*\(([0-9A-F-]{36})\).*/\1/')}
BUNDLE=app.trim.daybook
OUT=.impeccable/review/widgets
SIMAPP=.build/xcode/Build/Products/Debug-iphonesimulator/Daybook.app
THEMES=${THEMES:-"nocturne boss kiss slate graphite"}
PAGES=${PAGES:-"lock home large tinted tinted-large prompt"}
[ -n "$PHONE" ] || { echo "no iPhone 17 Pro simulator; set PHONE=<udid>"; exit 1; }
mkdir -p "$OUT"

xcodegen generate > /dev/null || exit 1
xcodebuild -project Daybook.xcodeproj -scheme Daybook -destination "platform=iOS Simulator,id=$PHONE" \
  -derivedDataPath .build/xcode -quiet build || exit 1
xcrun simctl boot "$PHONE" 2> /dev/null
xcrun simctl bootstatus "$PHONE" > /dev/null
xcrun simctl install "$PHONE" "$SIMAPP"
xcrun simctl status_bar "$PHONE" override --time 9:41
xcrun simctl ui "$PHONE" content_size large

# shot FILE [launch arguments...]
shot() {
  file=$1
  shift
  xcrun simctl terminate "$PHONE" "$BUNDLE" 2> /dev/null
  xcrun simctl launch "$PHONE" "$BUNDLE" -demo -demo-locale cs "$@" > /dev/null
  sleep 5
  xcrun simctl io "$PHONE" screenshot "$OUT/$file" 2> /dev/null
}

for theme in $THEMES; do
  for page in $PAGES; do
    shot "$page-$theme-light.png" -demo-widgets "$page" -demo-theme "$theme" -demo-light
    shot "$page-$theme-dark.png" -demo-widgets "$page" -demo-theme "$theme" -demo-dark
  done
done
# The clock: an event in progress (13:30), the evening with tomorrow's first (23:30).
shot home-1330.png -demo-widgets home -demo-hour 13:30 -demo-light
shot lock-1330.png -demo-widgets lock -demo-hour 13:30
shot home-2330.png -demo-widgets home -demo-hour 23:30 -demo-dark
shot lock-2330.png -demo-widgets lock -demo-hour 23:30
# Hiding: a calendar off, a category marked hidden; the prompt when access is refused.
shot home-off.png -demo-widgets home -demo-off -demo-light
shot large-hidden.png -demo-widgets large -demo-hidden -demo-light
shot home-denied.png -demo-widgets home -demo-denied -demo-light
# The snapshot's forced appearance against the system's.
shot home-forced-dark.png -demo-widgets home -demo-widgets-appearance dark -demo-light
shot home-forced-light.png -demo-widgets home -demo-widgets-appearance light -demo-dark
# What a locked device shows when the system hides the widgets' content (privacy redaction), the default theme.
shot redacted-lock.png -demo-widgets redacted
shot redacted-home-light.png -demo-widgets redacted-home -demo-light
shot redacted-large-dark.png -demo-widgets redacted-large -demo-dark
# English.
shot home-en.png -demo-widgets home -demo-locale en -demo-light
shot lock-en.png -demo-widgets lock -demo-locale en
# Dynamic Type at an accessibility size.
xcrun simctl ui "$PHONE" content_size accessibility-large
shot home-ax.png -demo-widgets home -demo-light
shot large-ax.png -demo-widgets large -demo-dark
shot lock-ax.png -demo-widgets lock
xcrun simctl ui "$PHONE" content_size large
# Increased Contrast, where this simctl has it.
if xcrun simctl ui "$PHONE" increase_contrast enabled 2> /dev/null; then
  shot home-ic.png -demo-widgets home -demo-light
  shot large-ic.png -demo-widgets large -demo-dark
  xcrun simctl ui "$PHONE" increase_contrast disabled
else
  echo "simctl cannot switch Increased Contrast here: check it on a device"
fi
xcrun simctl status_bar "$PHONE" clear
echo "$OUT"
