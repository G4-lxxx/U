#!/usr/bin/env bash
# يحوّل فيديو أفقي إلى مقاطع تيك توك عمودية 1080x1920
# الاستخدام: ./make_tiktok.sh input.mp4 [طول المقطع بالثواني، الافتراضي 60]
set -euo pipefail
IN="$1"; LEN="${2:-60}"; OUT="$(dirname "$0")/out"; mkdir -p "$OUT"
DUR=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$IN" | cut -d. -f1)
i=1
for ((s=0; s<DUR; s+=LEN)); do
  ffmpeg -y -v error -ss "$s" -t "$LEN" -i "$IN" -filter_complex \
    "[0:v]scale=1080:1920:force_original_aspect_ratio=increase,crop=1080:1920,boxblur=25:2,eq=brightness=-0.15[bg]; \
     [0:v]scale=1080:-2[fg]; [bg][fg]overlay=(W-w)/2:(H-h)/2,format=yuv420p[v]" \
    -map "[v]" -map 0:a? -c:v libx264 -preset medium -crf 20 -r 30 \
    -c:a aac -b:a 160k -af loudnorm=I=-14:TP=-1.5 -movflags +faststart \
    "$OUT/part_$(printf %02d $i).mp4"
  echo "تم: part_$(printf %02d $i).mp4"; i=$((i+1))
done
