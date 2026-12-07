#!/bin/sh
# Captures the App Store screenshots from demo data into dist/app-store-screenshots/<cs|en>/<iphone|ipad|mac>/:
# 01-month, 02-week, 03-day, 04-search, 05-categories, dark appearance, default theme, no frames.
# Sizes (App Store Connect, screenshot specifications): iPhone 6.9" 1320 x 2868, iPad 13" 2064 x 2752,
# Mac 2880 x 1800. Every file is flattened (no alpha channel) and its size checked.
# Run from the repo root. Needs an iPhone 17 Pro Max and an iPad Pro 13-inch (M5) simulator on iOS 26;
# override them with PHONE=<udid> TABLET=<udid>. SKIP_MAC=1 captures iPhone and iPad only, SKIP_SIM=1
# the Mac only; LANGS="cs" (or en) captures one language.
# The Mac shots need Screen Recording permission and a 2x screen that fits a 1440 x 900 window; they
# capture only the window of the demo instance this script starts, by its process id, and quit only it.
# The simulators are changed for the captures: language and region per set, dark appearance, a fixed
# status bar (9:41; 17 November on the English iPad) and iPad's windowed-apps mode off (its resize grip would show).
PHONE=${PHONE:-3418A0D8-3DA2-4E46-961F-CCEA59BE6F05}
TABLET=${TABLET:-386CE694-158B-4A49-AA6B-AEC1291F9DC1}
BUNDLE=app.trim.daybook
OUT=dist/app-store-screenshots
SIMAPP=.build/xcode/Build/Products/Debug-iphonesimulator/Daybook.app
MACAPP=.build/xcode/Build/Products/Debug/Daybook.app
TMP=$(mktemp -d)
# The demo clock at 9:15: week and day open at 8:00, and the now line runs clear of the blocks' text.
DEMO_VALUES="-demo-hour 9:15"
# Categories shown as synced through iCloud, as the shipped app keeps them (the demo default is device-only).
DEMO_FLAGS="-demo -demo-dark -demo-icloud-syncing"

command -v xcodegen > /dev/null || PATH=/opt/homebrew/bin:$PATH
xcodegen generate > /dev/null || exit 1
xcodebuild -project Daybook.xcodeproj -scheme Daybook -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath .build/xcode -quiet build || exit 1
if [ "$SKIP_MAC" != 1 ]; then
  xcodebuild -project Daybook.xcodeproj -scheme Daybook -destination 'platform=macOS' \
    -derivedDataPath .build/xcode -quiet build || exit 1
fi

# keep FILE OUT SAMPLE_X SAMPLE_Y WIDTH HEIGHT: flattens FILE into OUT and checks its pixel size.
keep() {
  mkdir -p "$(dirname "$2")"
  swift scripts/flatten-png.swift "$1" "$2" "$3" "$4" || { echo "could not flatten $1"; return; }
  size=$(sips -g pixelWidth -g pixelHeight "$2" | awk '/pixelWidth/ { w = $2 } /pixelHeight/ { h = $2 } END { print w "x" h }')
  [ "$size" = "$5x$6" ] || echo "WRONG SIZE $size (want $5x$6): $2"
}

# statusbar DEVICE: full signal and battery, no carrier, 9:41. The English iPad (whose status bar shows the
# date) also pins Tuesday 17 November; set together with the other overrides the date comes out as "Fri",
# so the time goes in a call of its own. simctl formats a pinned date in English only ("Tue 17 11" in
# Czech), so the Czech iPad keeps the real date. The iPhone shows no date. British English writes "09:41".
statusbar() {
  xcrun simctl status_bar "$1" override --dataNetwork wifi --wifiMode active --wifiBars 3 --cellularMode active \
    --cellularBars 4 --operatorName "" --batteryState charged --batteryLevel 100
  if [ "$LANG_ID" = en ] && [ "$1" = "$TABLET" ]; then
    # 08:41 UTC is 9:41 on this Mac (Prague, CET); the simulator shows the host time zone.
    xcrun simctl status_bar "$1" override --time "2026-11-17T08:41:00.000Z"
  else
    xcrun simctl status_bar "$1" override --time "9:41"
  fi
}

# prepare DEVICE LANGUAGE LOCALE: the whole simulator in that language (the iPad status bar shows the
# date), restarted, with the clean status bar.
prepare() {
  xcrun simctl boot "$1" 2> /dev/null
  xcrun simctl bootstatus "$1" > /dev/null
  xcrun simctl spawn "$1" defaults write -g AppleLanguages -array "$2"
  xcrun simctl spawn "$1" defaults write -g AppleLocale "$3"
  # iPadOS 26 draws a resize grip in the corner of windowed apps; full-screen apps have none.
  flags="$HOME/Library/Developer/CoreSimulator/Devices/$1/data/Library/Preferences/FeatureFlags/Domain"
  mkdir -p "$flags"
  [ -f "$flags/SpringBoard.plist" ] || plutil -create xml1 "$flags/SpringBoard.plist"
  plutil -replace FlexibleWindowing -json '{"Enabled":false}' "$flags/SpringBoard.plist"
  xcrun simctl shutdown "$1"
  xcrun simctl boot "$1"
  xcrun simctl bootstatus "$1" > /dev/null
  xcrun simctl install "$1" "$SIMAPP"
  xcrun simctl ui "$1" appearance dark
  xcrun simctl ui "$1" content_size large
  statusbar "$1"
  sleep 6
}

# shot DEVICE FILE [launch arguments...]: a raw simulator screenshot into $TMP.
shot() {
  device=$1
  file=$2
  shift 2
  xcrun simctl terminate "$device" "$BUNDLE" 2> /dev/null
  # shellcheck disable=SC2086
  xcrun simctl launch "$device" "$BUNDLE" $DEMO_VALUES -AppleLanguages "($LANG_ID)" -AppleLocale "$LOCALE" "$@" \
    $DEMO_FLAGS > /dev/null
  sleep 8
  xcrun simctl io "$device" screenshot "$TMP/$file" 2> /dev/null
}

# macshot FILE [launch arguments...]: only the demo instance's window, no shadow, into $TMP.
# AppKit reads the arguments as "-key value" pairs and a stray word as a document to open, which leaves
# the app without its window: options with a value first, plain flags last.
macshot() {
  file=$1
  shift
  # shellcheck disable=SC2086
  open -n "$MACAPP" --args -ApplePersistenceIgnoreState YES $DEMO_VALUES -AppleLanguages "($LANG_ID)" \
    -AppleLocale "$LOCALE" "$@" $DEMO_FLAGS
  pid=""
  window=""
  for second in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15; do
    sleep 1
    [ -n "$pid" ] || pid=$(pgrep -nf "$PWD/$MACAPP/Contents/MacOS/Daybook")
    [ -n "$pid" ] && window=$(swift scripts/window-id.swift Daybook --pid "$pid")
    [ -n "$window" ] && break
  done
  if [ -n "$window" ]; then
    sleep 4
    screencapture -x -o -l "$window" "$TMP/$file" || echo "mac capture refused: $file"
  else
    echo "the demo instance opened no window, skipped $file"
  fi
  # Only the instance started here: the user's own Daybook keeps running.
  [ -n "$pid" ] && kill "$pid"
  sleep 2
}

for LANG_ID in ${LANGS:-cs en}; do
  if [ "$LANG_ID" = en ]; then LOCALE=en_GB; QUERY=emma; KIDS=Kids; else LOCALE=cs_CZ; QUERY=ema; KIDS=Děti; fi
  dir=$OUT/$LANG_ID

  if [ "$SKIP_SIM" != 1 ]; then
  prepare "$PHONE" "$LANG_ID" "$LOCALE"
  # A first search shows the keyboard's one-time swipe-typing tip; the real capture comes after it.
  shot "$PHONE" warmup.png -demo-search-query "$QUERY" -demo-search
  shot "$PHONE" phone-month.png
  shot "$PHONE" phone-week.png -demo-week
  shot "$PHONE" phone-day.png -demo-day-view
  # iPhone: with the keyboard, as search is used; without it the bottom field cuts the query short.
  shot "$PHONE" phone-search.png -demo-search-query "$QUERY" -demo-search
  # iPhone: the calendars sheet at half height over the month, on its categories.
  shot "$PHONE" phone-categories.png -demo-calendars -demo-categories
  xcrun simctl terminate "$PHONE" "$BUNDLE" 2> /dev/null
  for scene in month week day search categories; do
    case $scene in month) n=01 ;; week) n=02 ;; day) n=03 ;; search) n=04 ;; categories) n=05 ;; esac
    keep "$TMP/phone-$scene.png" "$dir/iphone/$n-$scene.png" 1 1 1320 2868
  done

  prepare "$TABLET" "$LANG_ID" "$LOCALE"
  shot "$TABLET" tablet-month.png
  shot "$TABLET" tablet-week.png -demo-week
  shot "$TABLET" tablet-day.png -demo-day-view
  shot "$TABLET" tablet-search.png -demo-search-query "$QUERY" -demo-search -demo-search-unfocused
  # iPad: the rail lists the categories; the editor of Děti/Kids (colour, symbol) over the month.
  shot "$TABLET" tablet-categories.png -demo-category-editor-name "$KIDS" -demo-category-editor
  xcrun simctl terminate "$TABLET" "$BUNDLE" 2> /dev/null
  for scene in month week day search categories; do
    case $scene in month) n=01 ;; week) n=02 ;; day) n=03 ;; search) n=04 ;; categories) n=05 ;; esac
    keep "$TMP/tablet-$scene.png" "$dir/ipad/$n-$scene.png" 1 1 2064 2752
  done
  fi

  if [ "$SKIP_MAC" != 1 ]; then
    macshot mac-month.png
    macshot mac-week.png -demo-week
    macshot mac-day.png -demo-day-view
    macshot mac-search.png -demo-search-query "$QUERY" -demo-search -demo-search-unfocused
    # Mac: the editor of Děti/Kids at its colour and hatching, a sheet on the month (the window's capture
    # includes its sheet); the rail lists the categories with their colours.
    macshot mac-categories.png -demo-category-editor-name "$KIDS" -demo-category-editor
    for scene in month week day search categories; do
      case $scene in month) n=01 ;; week) n=02 ;; day) n=03 ;; search) n=04 ;; categories) n=05 ;; esac
      # The rounded corners take the rail's colour.
      [ -f "$TMP/mac-$scene.png" ] && keep "$TMP/mac-$scene.png" "$dir/mac/$n-$scene.png" 40 900 2880 1800
    done
  fi
done

if [ "$SKIP_SIM" != 1 ]; then
  for device in "$PHONE" "$TABLET"; do
    xcrun simctl status_bar "$device" clear
  done
fi
rm -rf "$TMP"
find "$OUT" -name '*.png' | sort | while read -r file; do
  echo "$file $(sips -g pixelWidth -g pixelHeight -g hasAlpha "$file" | awk 'NR > 1 { printf "%s ", $2 }')"
done
