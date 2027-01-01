#!/bin/bash
# Makes docs/onboarding.mp4, .vtt and .webp. Usage: bash video/make.sh <model folder> <work folder>
set -euo pipefail
cd "$(dirname "$0")"
MODEL=$1 WORK=$2
"${PYTHON:-python3}" sound.py "$MODEL" "$WORK"
node render.cjs "$WORK"
node render.cjs "$WORK" poster

# Measure the loudness first, then bring it to -16 LUFS without squeezing it.
LOUD=loudnorm=I=-16:TP=-1.5:LRA=11
number() { sed -n "s/.*\"$1\" : \"\(.*\)\".*/\1/p" "$WORK/loudness.txt"; }
ffmpeg -hide_banner -nostats -i "$WORK/narration.wav" -af $LOUD:print_format=json -f null - 2> "$WORK/loudness.txt"
LOUD+=:measured_I=$(number input_i):measured_TP=$(number input_tp):measured_LRA=$(number input_lra)
LOUD+=:measured_thresh=$(number input_thresh):offset=$(number target_offset):linear=true
ffmpeg -v error -y -i "$WORK/picture.mp4" -i "$WORK/narration.wav" -c:v copy -af "$LOUD,aresample=48000" \
    -c:a aac -b:a 128k -ac 2 -movflags +faststart ../docs/onboarding.mp4
ffmpeg -v error -y -i "$WORK/poster.png" -vf scale=1280:-1 -quality 88 ../docs/onboarding.webp
cp "$WORK/onboarding.vtt" ../docs/onboarding.vtt
