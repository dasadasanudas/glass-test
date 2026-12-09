#!/bin/bash
# cap27: uniform + frame capture of NSGlassEffectView on macOS 27 for one Liquid Glass slider value (lgx/cap27.txt).
# Started from drag/gg27.sh when the commit subject starts with "[gg] cap27" (lgx/runner.txt = xcode-27).
# Results on branch lgx-results27-t<value>.
OUT="$RUNNER_TEMP/lgx-cap"; mkdir -p "$OUT"
T() { perl -e 'alarm shift; exec @ARGV' "$@"; }
TINT=$(tr -d ' \r\n' < lgx/cap27.txt 2>/dev/null); [ -z "$TINT" ] && TINT=0.5
sw_vers > "$OUT/system.txt" 2>&1
defaults write com.apple.universalaccess reduceTransparency -bool false || true
{ echo "requested $TINT"; defaults read -g NSGlassTintAmount; defaults read-type -g NSGlassTintAmount; } > "$OUT/tint.txt" 2>&1
defaults write -g NSGlassTintAmount -float "$TINT"; sleep 1
{ echo "after write"; defaults read -g NSGlassTintAmount; defaults read-type -g NSGlassTintAmount; } >> "$OUT/tint.txt" 2>&1
python3 lgx/patch27.py lgx/capture.m > "$OUT/patch.txt" 2>&1; cat "$OUT/patch.txt"
clang -fno-objc-arc -fobjc-exceptions -O1 -Wno-deprecated-declarations -Wno-objc-multiple-method-names \
  -framework AppKit -framework QuartzCore -framework Metal -framework AVFoundation -framework CoreMedia \
  -framework ImageIO -framework CoreGraphics lgx/capture.m -o "$RUNNER_TEMP/cap" > "$OUT/compile.txt" 2>&1
echo "clang exit $?" >> "$OUT/compile.txt"; cat "$OUT/compile.txt"
codesign -s - -f "$RUNNER_TEMP/cap" || true
R="$RUNNER_TEMP/res"; mkdir -p "$R/res"
if [ -x "$RUNNER_TEMP/cap" ]; then
  mkdir -p "$OUT/full"
  T 640 "$RUNNER_TEMP/cap" "$OUT/full" move full 620 -NSGlassTintAmount "$TINT" > "$OUT/full/stdout.txt" 2>&1; echo "exit $?" >> "$OUT/full/stdout.txt"
  tail -2 "$OUT/full/log.txt"; grep -c '^SCENE' "$OUT/full/log.txt" > "$R/res/summary.txt" 2>&1
  ( cd "$OUT/full" && zip -qr -9 "$R/res/cap27.zip" . )
fi
defaults write -g NSGlassTintAmount -float 0.5
cp "$OUT/patch.txt" "$OUT/compile.txt" "$OUT/system.txt" "$OUT/tint.txt" "$R/res/" 2>/dev/null
echo "$GITHUB_RUN_ID $(git rev-parse HEAD) cap27 tint $TINT" > "$R/res/run_id.txt"
gh auth setup-git >/dev/null 2>&1 || true
B="lgx-results27-t$TINT"
( cd "$R" && git init -q && git config user.name lgx-bot && git config user.email lgx-bot@users.noreply.github.com && git checkout -q -b "$B" && git add res && git commit -qm "cap27 tint $TINT $GITHUB_RUN_ID" && git push -q -f "https://github.com/${REPO}.git" "$B" ) || echo "publish failed"
exit 0
