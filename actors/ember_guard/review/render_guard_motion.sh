#!/usr/bin/env bash
set -euo pipefail

if (( $# < 1 || $# > 2 )); then
  printf 'Usage: %s OUTPUT_DIRECTORY [CLIP_NAME]\n' "$0" >&2
  exit 2
fi

review_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
project_dir=$(cd -- "$review_dir/../../.." && pwd)
output_dir=$1
frame_dir=$(mktemp -d)
trap 'rm -rf -- "$frame_dir"' EXIT

mkdir -p -- "$output_dir"
capture_args=("$frame_dir")
if (( $# == 2 )); then
  capture_args+=("$2")
fi

godot --path "$project_dir" --audio-driver Dummy --rendering-method gl_compatibility --disable-vsync \
  --script res://actors/ember_guard/review/capture_guard_motion.gd -- "${capture_args[@]}"

shopt -s nullglob
for frames in "$frame_dir"/*/; do
  name=$(basename -- "$frames")
  ffmpeg -y -hide_banner -loglevel error -framerate 30 -start_number 0 -i "$frames/%04d.png" \
    -c:v libx264 -preset fast -crf 19 -pix_fmt yuv420p -movflags +faststart -threads 2 \
    "$output_dir/$name.mp4"
done

for sheet in "$frame_dir"/*-contact.png; do
  cp -- "$sheet" "$output_dir/"
done
