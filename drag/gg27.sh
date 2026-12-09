#!/bin/bash
# gg: macOS 27 Golden Gate glass references (run with lgx/runner.txt = xcode-27, commit subject starting with [gg]). Branch gg-<major>.
#   metal/  : QuartzCore, CoreUI and RenderBox metallibs (the glass shaders), to diff against the macOS 26 dump
#   prefs/  : global defaults before and after every Liquid Glass slider change (to find the key), defaults find glass/tint
#   shots/  : desk, File menu, Control Center, Notification Center, Spotlight per slider state, on the 32 pt tile wallpaper
#   ax/     : System Settings > Appearance tree (the slider), Control Center tree
# Reduce Transparency / Motion / Contrast off.
set +e
T() { perl -e 'alarm shift; exec @ARGV' "$@"; }
S="$RUNNER_TEMP/gg"; mkdir -p "$S/ax" "$S/shots" "$S/metal" "$S/prefs"; LOG="$S/log.txt"
sw_vers > "$S/os.txt"; V=$(sw_vers -productVersion | cut -d. -f1)
clang -O1 -framework ApplicationServices -framework CoreFoundation drag/axtree.c -o "$RUNNER_TEMP/axtree" > "$S/compile.txt" 2>&1; echo "axtree $?" >> "$S/compile.txt"
clang -O1 -framework ApplicationServices drag/mouse.c -o "$RUNNER_TEMP/mouse" >> "$S/compile.txt" 2>&1; echo "mouse $?" >> "$S/compile.txt"
find /System/Library/Frameworks/QuartzCore.framework /System/Library/PrivateFrameworks/CoreUI.framework /System/Library/PrivateFrameworks/RenderBox.framework -name '*.metallib' 2>/dev/null | while read -r f; do cp "$f" "$S/metal/$(echo "$f" | sed 's#^/##; s#/#__#g')"; done
ls -la "$S/metal" >> "$LOG" 2>&1
for k in reduceTransparency reduceMotion increaseContrast differentiateWithoutColor; do defaults write com.apple.universalaccess $k -bool false; done
defaults read -g > "$S/prefs/global_0_start.txt" 2>&1
defaults read com.apple.universalaccess > "$S/prefs/ua.txt" 2>&1
for w in glass Glass tint Tint liquid Liquid diffusion Diffusion; do echo "== $w"; T 40 defaults find "$w" 2>&1 | head -60; done > "$S/prefs/find.txt" 2>&1
python3 drag/wall.py "$S" >> "$LOG" 2>&1
killall Dock ControlCenter SystemUIServer NotificationCenter Spotlight WindowManager Finder >> "$LOG" 2>&1; sleep 8
osascript -l JavaScript -e 'ObjC.import("AppKit"); var w = $.NSWorkspace.sharedWorkspace; "RT=" + w.accessibilityDisplayShouldReduceTransparency + " RM=" + w.accessibilityDisplayShouldReduceMotion' >> "$LOG" 2>&1
osascript -e "tell application \"System Events\" to tell every desktop to set picture to (POSIX file \"$S/wall_tiles.png\")" >> "$LOG" 2>&1; sleep 2
AX() { local P; P=$(pgrep -x "$1" | head -1); [ -n "$P" ] && T 40 "$RUNNER_TEMP/axtree" $P ${3:-14} > "$S/ax/$2.txt" 2>&1; }
esc() { osascript -e 'tell application "System Events" to key code 53' >> "$LOG" 2>&1; sleep 0.8; }
full() { screencapture -x "$S/shots/$1.png" 2>> "$LOG"; }
dark() { osascript -e "tell application \"System Events\" to tell appearance preferences to set dark mode to $1" >> "$LOG" 2>&1; sleep 3; }
click() { "$RUNNER_TEMP/mouse" move $1 $2 >> "$LOG" 2>&1; sleep 0.3; "$RUNNER_TEMP/mouse" down $1 $2 >> "$LOG" 2>&1; sleep 0.12; "$RUNNER_TEMP/mouse" up $1 $2 >> "$LOG" 2>&1; }
finder() { osascript -e 'tell application "Finder" to close every window' >> "$LOG" 2>&1; osascript -e 'tell application "Finder" to activate' >> "$LOG" 2>&1; sleep 1.5; }
# one set of scenes; $1 = tag
scenes() {
  finder; "$RUNNER_TEMP/mouse" move 500 400 >> "$LOG" 2>&1; sleep 0.5; full "desk_$1"
  ( T 12 osascript -e 'tell application "System Events" to tell process "Finder" to click menu bar item "File" of menu bar 1' >> "$LOG" 2>&1 & )
  sleep 2; full "menu_File_$1"; esc; esc
  click 851 14; sleep 2.5; full "cc_$1"; [ "$1" = default_light ] && AX ControlCenter cc 16; esc; sleep 0.5; click 400 500; sleep 0.8
  click 940 14; sleep 2.5; full "nc_$1"; esc; sleep 0.5; click 400 500; sleep 0.8
  osascript -e 'tell application "System Events" to keystroke space using command down' >> "$LOG" 2>&1; sleep 2; full "spot0_$1"; esc; esc
  echo "scenes $1 $(date +%T)" >> "$LOG"
}
dark false; scenes default_light
osascript -e 'tell application "Finder" to make new Finder window' >> "$LOG" 2>&1; sleep 2.5; full finder_window_default_light
dark true; scenes default_dark; dark false
# System Settings > Appearance: find the Liquid Glass slider
open 'x-apple.systempreferences:com.apple.Appearance-Settings.extension' >> "$LOG" 2>&1; sleep 7
full settings_appearance; AX "System Settings" settings_appearance 30
osascript -e 'tell application "System Events" to tell process "System Settings" to set frontmost to true' >> "$LOG" 2>&1
SL='tell application "System Events" to tell process "System Settings"
  set out to ""
  set n to 0
  repeat with e in (entire contents of window 1)
    try
      if class of e is slider then
        set n to n + 1
        set out to out & n & " | " & (description of e as text) & " | " & (value of e as text) & " | " & (minimum value of e as text) & " | " & (maximum value of e as text) & linefeed
      end if
    end try
  end repeat
  return out
end tell'
T 90 osascript -e "$SL" > "$S/prefs/sliders.txt" 2>&1; cat "$S/prefs/sliders.txt" >> "$LOG"
# set every slider of the Appearance pane to its minimum / maximum (only the Liquid Glass slider is expected there), restoring the start value at the end
setall() {
  T 90 osascript -e "tell application \"System Events\" to tell process \"System Settings\"
  repeat with e in (entire contents of window 1)
    try
      if class of e is slider then
        if \"$1\" is \"min\" then
          set value of e to (minimum value of e)
        else if \"$1\" is \"max\" then
          set value of e to (maximum value of e)
        else
          set value of e to (((minimum value of e) + (maximum value of e)) / 2)
        end if
      end if
    end try
  end repeat
end tell" >> "$LOG" 2>&1; sleep 2
  T 90 osascript -e "$SL" > "$S/prefs/sliders_$1.txt" 2>&1; full "settings_$1"; defaults read -g > "$S/prefs/global_$1.txt" 2>&1
}
if grep -q '|' "$S/prefs/sliders.txt"; then
  setall min; scenes clear_light; dark true; scenes clear_dark; dark false
  open 'x-apple.systempreferences:com.apple.Appearance-Settings.extension' >> "$LOG" 2>&1; sleep 4
  setall max; scenes tinted_light; dark true; scenes tinted_dark; dark false
  open 'x-apple.systempreferences:com.apple.Appearance-Settings.extension' >> "$LOG" 2>&1; sleep 4
  setall mid; scenes mid_light
else
  echo "no slider found over AX: trying the Tahoe defaults key" >> "$LOG"
  for v in 0 1; do
    defaults write -g NSGlassDiffusionSetting -int $v; killall Dock ControlCenter SystemUIServer Finder >> "$LOG" 2>&1; sleep 8
    scenes key${v}_light
  done
  defaults delete -g NSGlassDiffusionSetting >> "$LOG" 2>&1
fi
osascript -e 'tell application "System Settings" to quit' >> "$LOG" 2>&1
defaults read -g > "$S/prefs/global_9_end.txt" 2>&1
ls -la "$S/shots" >> "$LOG"
( cd "$S" && zip -qr -9 "$RUNNER_TEMP/gg.zip" . )
R="$RUNNER_TEMP/resg"; mkdir -p "$R/res"; cp "$RUNNER_TEMP/gg.zip" "$LOG" "$S/compile.txt" "$R/res/" 2>/dev/null
echo "$GITHUB_RUN_ID $(git rev-parse HEAD) gg $V" > "$R/res/run_id.txt"
gh auth setup-git >/dev/null 2>&1 || true
( cd "$R" && git init -q && git config user.name lgx-bot && git config user.email lgx-bot@users.noreply.github.com && git checkout -q -b "gg-$V" && git add res && git commit -qm "gg $V $GITHUB_RUN_ID" && git push -q -f "https://github.com/${REPO}.git" "gg-$V" ) || echo "publish failed"
exit 0
