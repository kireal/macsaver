#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
# Run scripts/smoke.sh first to build the Metal frame inspector.
target/inspect movie | ffmpeg -hide_banner -loglevel error -y -f rawvideo -pix_fmt bgra \
    -video_size 1920x1080 -framerate 30 -i - -an -c:v libx264 -crf 16 -preset fast \
    -pix_fmt yuv420p -movflags +faststart dist/MacSaver-preview.mp4
ffprobe -v error -select_streams v:0 -show_entries stream=codec_name,width,height,nb_frames,duration \
    -of default=nw=1 dist/MacSaver-preview.mp4
