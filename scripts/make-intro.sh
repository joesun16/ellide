#!/bin/zsh
# Render the introduction to docs/intro-{en,zh}.gif, plus MP4s in dist.  Usage: scripts/make-intro.sh   (needs ffmpeg)
# The frames come from the same code the app plays, so rerun this after changing IntroScenes.swift.
set -e
R=${0:a:h:h}; [ -f $R/local.env ] && source $R/local.env
B=${ELLIDE_BUILD_DIR:-$R/.build}; $R/scripts/build.sh debug; mkdir -p $B/dist $R/docs
make() {
  local T=$(mktemp -d)
  $B/dist/debug/Ellide.app/Contents/MacOS/Ellide --lab $T intro $1 25
  ffmpeg -v error -y -framerate 25 -i $T/%05d.png -c:v libx264 -crf 18 -pix_fmt yuv420p -movflags +faststart $B/dist/Ellide-intro-$2.mp4
  rm -rf "${T:?}"
  # From the video, not the PNGs: ffmpeg drops identical PNG frames without lengthening the ones before them.
  ffmpeg -v error -y -i $B/dist/Ellide-intro-$2.mp4 -vf "fps=12.5,scale=720:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=96:stats_mode=diff[p];[b][p]paletteuse=dither=none:diff_mode=rectangle" $R/docs/intro-$2.gif
}
make en en & make zh-Hans zh & wait
ls -lh $R/docs/intro-*.gif $B/dist/Ellide-intro-*.mp4
