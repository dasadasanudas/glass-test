#!/bin/bash
# gg v2: macOS 27 Golden Gate glass at each Liquid Glass slider state (lgx/runner.txt = xcode-27, commit subject starting with [gg]).
# A subject starting with "[gg] cap27" runs lgx/run27.sh instead (uniform capture).
#   prefs/ : NSGlassTintAmount after dragging the real slider in System Settings > Appearance to each end, global defaults per state
#   shots/ : desk + Dock, File menu, Control Center, Notification Center, Spotlight, Finder window per state, light and dark, 32 pt tile wallpaper
#   ax/    : System Settings > Appearance tree before and after each drag
# Reduce Transparency / Motion / Contrast off. Branch gg-<major>.
case "$(git log -1 --format=%s)" in "[gg] cap27"*) bash lgx/run27.sh; exit 0;; esac
set +e
T() { perl -e 'alarm shift; exec @ARGV' "$@"; }
S="$RUNNER_TEMP/gg"; mkdir -p "$S/ax" "$S/shots" "$S/prefs"; LOG="$S/log.txt"
sw_vers > "$S/os.txt"; V=$(sw_vers -productVersion | cut -d. -f1)
clang -O1 -framework ApplicationServices -framework CoreFoundation drag/axtree.c -o "$RUNNER_TEMP/axtree" > "$S/compile.txt" 2>&1; echo "axtree $?" >> "$S/compile.txt"
clang -O1 -framework ApplicationServices drag/mouse.c -o "$RUNNER_TEMP/mouse" >> "$S/compile.txt" 2>&1; echo "mouse $?" >> "$S/compile.txt"
for k in reduceTransparency reduceMotion increaseContrast differentiateWithoutColor; do defaults write com.apple.universalaccess $k -bool false; done
defaults read -g > "$S/prefs/global_0_start.txt" 2>&1
{ defaults read -g NSGlassTintAmount; defaults read-type -g NSGlassTintAmount; } > "$S/prefs/slider.txt" 2>&1
python3 drag/wall.py "$S" >> "$LOG" 2>&1
restart() { killall Dock ControlCenter SystemUIServer NotificationCenter Spotlight WindowManager Finder >> "$LOG" 2>&1; sleep 8; }
restart
osascript -e "tell application \"System Events\" to tell every desktop to set picture to (POSIX file \"$S/wall_tiles.png\")" >> "$LOG" 2>&1; sleep 2
AX() { local P; P=$(pgrep -x "$1" | head -1); [ -n "$P" ] && T 40 "$RUNNER_TEMP/axtree" $P ${3:-14} > "$S/ax/$2.txt" 2>&1; }
esc() { osascript -e 'tell application "System Events" to key code 53' >> "$LOG" 2>&1; sleep 0.8; }
full() { screencapture -x "$S/shots/$1.png" 2>> "$LOG"; }
dark() { osascript -e "tell application \"System Events\" to tell appearance preferences to set dark mode to $1" >> "$LOG" 2>&1; sleep 3; }
click() { "$RUNNER_TEMP/mouse" move $1 $2 >> "$LOG" 2>&1; sleep 0.3; "$RUNNER_TEMP/mouse" down $1 $2 >> "$LOG" 2>&1; sleep 0.12; "$RUNNER_TEMP/mouse" up $1 $2 >> "$LOG" 2>&1; }
finder() { osascript -e 'tell application "Finder" to close every window' >> "$LOG" 2>&1; osascript -e 'tell application "Finder" to activate' >> "$LOG" 2>&1; sleep 1.5; }
scenes() {
  finder; "$RUNNER_TEMP/mouse" move 500 400 >> "$LOG" 2>&1; sleep 0.5; full "desk_$1"
  ( T 12 osascript -e 'tell application "System Events" to tell process "Finder" to click menu bar item "File" of menu bar 1' >> "$LOG" 2>&1 & )
  sleep 2; full "menu_File_$1"; esc; esc
  click 851 14; sleep 2.5; full "cc_$1"; esc; sleep 0.5; click 400 500; sleep 0.8
  click 940 14; sleep 3.5; full "nc_$1"; esc; sleep 0.5; click 400 500; sleep 0.8
  osascript -e 'tell application "System Events" to keystroke space using command down' >> "$LOG" 2>&1; sleep 2; full "spot0_$1"; esc; esc
  osascript -e 'tell application "Finder" to make new Finder window' >> "$LOG" 2>&1; sleep 2.2; full "finder_$1"
  osascript -e 'tell application "Finder" to close every window' >> "$LOG" 2>&1; sleep 0.6
  echo "scenes $1 $(date +%T) tint=$(defaults read -g NSGlassTintAmount 2>&1)" >> "$LOG"
}
both() { dark false; scenes "$1_light"; dark true; scenes "$1_dark"; dark false; }
SX=608; SY=409; SW=220; SH=16; CUR=0.5
geo() { local L; L=$(grep -m1 'Liquid Glass Tint Amount' "$S/ax/$1.txt"); echo "slider line ($1): $L" >> "$S/prefs/slider.txt"
  if [ -n "$L" ]; then set -- $(echo "$L" | awk -F'\t' '{print $(NF-3), $(NF-2), $(NF-1), $NF}'); SX=$1; SY=$2; SW=$3; SH=$4; fi
  echo "slider geo $SX $SY $SW $SH" >> "$S/prefs/slider.txt"; }
drag_to() { local y x0 x1 i xi
  y=$(python3 -c "print($SY + $SH / 2)"); x0=$(python3 -c "print($SX + 10 + ($SW - 20) * $CUR)")
  x1=$(python3 -c "print($SX + 10 + ($SW - 20) * $1 + (30 if $1 > 0.5 else -30))")
  "$RUNNER_TEMP/mouse" move $x0 $y >> "$LOG" 2>&1; sleep 0.5; "$RUNNER_TEMP/mouse" down $x0 $y >> "$LOG" 2>&1; sleep 0.3
  for i in 1 2 3 4 5 6 7 8 9 10; do xi=$(python3 -c "print($x0 + ($x1 - $x0) * $i / 10)"); "$RUNNER_TEMP/mouse" drag $xi $y >> "$LOG" 2>&1; sleep 0.06; done
  sleep 0.4; "$RUNNER_TEMP/mouse" up $x1 $y >> "$LOG" 2>&1; sleep 2
  CUR=$(defaults read -g NSGlassTintAmount 2>/dev/null); echo "drag_to $1 -> NSGlassTintAmount=$CUR" >> "$S/prefs/slider.txt"; }
state() {
  open 'x-apple.systempreferences:com.apple.Appearance-Settings.extension' >> "$LOG" 2>&1; sleep 7
  osascript -e 'tell application "System Events" to tell process "System Settings" to set frontmost to true' >> "$LOG" 2>&1; sleep 1
  AX "System Settings" "settings_pre_$1" 30; geo "settings_pre_$1"
  CUR=$(defaults read -g NSGlassTintAmount 2>/dev/null); [ -z "$CUR" ] && CUR=0.5
  drag_to $2; full "settings_$1"; AX "System Settings" "settings_post_$1" 30
  echo "after ($1): $(grep -m1 'Liquid Glass Tint Amount' "$S/ax/settings_post_$1.txt")" >> "$S/prefs/slider.txt"
  osascript -e 'tell application "System Settings" to quit' >> "$LOG" 2>&1; sleep 2
  if [ "$(python3 -c "print(1 if abs(float('${CUR:-9}') - $2) < 0.02 else 0)" 2>/dev/null)" != 1 ]; then
    echo "$1: the drag did not reach $2 (got '$CUR'), writing the default directly" >> "$S/prefs/slider.txt"; defaults write -g NSGlassTintAmount -float $2
  fi
  defaults read -g > "$S/prefs/global_$1.txt" 2>&1
  restart; both "$1"
}
both default
state clear 0
state tinted 1
for v in 0.25 0.75; do defaults write -g NSGlassTintAmount -float $v; restart; dark false; scenes "t${v}_light"; done
defaults write -g NSGlassTintAmount -float 0.5
defaults read -g > "$S/prefs/global_9_end.txt" 2>&1
ls -la "$S/shots" >> "$LOG"
( cd "$S" && zip -qr -9 "$RUNNER_TEMP/gg.zip" . )
R="$RUNNER_TEMP/resg"; mkdir -p "$R/res"; cp "$RUNNER_TEMP/gg.zip" "$LOG" "$S/compile.txt" "$S/prefs/slider.txt" "$R/res/" 2>/dev/null
echo "$GITHUB_RUN_ID $(git rev-parse HEAD) gg2 $V" > "$R/res/run_id.txt"
gh auth setup-git >/dev/null 2>&1 || true
( cd "$R" && git init -q && git config user.name lgx-bot && git config user.email lgx-bot@users.noreply.github.com && git checkout -q -b "gg2-$V" && git add res && git commit -qm "gg2 $V $GITHUB_RUN_ID" && git push -q -f "https://github.com/${REPO}.git" "gg2-$V" ) || echo "publish failed"
exit 0
