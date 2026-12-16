#!/usr/bin/env bash
# يحوّل فيديو أفقي إلى مقاطع تيك توك عمودية 1080x1920 مع ترجمة عربية محروقة على الشاشة
# الاستخدام: ./make_tiktok.sh input.mp4 [طول المقطع بالثواني، الافتراضي 60]
#   NO_SUBS=1      بدون ترجمة
#   MODEL=small    موديل أسرع (الافتراضي medium، أدق)
#   SUBS=file.ass  استخدم ملف ترجمة جاهز (مثلاً بعد ما تعدّله يدوياً)
set -euo pipefail
IN="$1"; LEN="${2:-60}"
DIR="$(cd "$(dirname "$0")" && pwd)"; OUT="$DIR/out"; mkdir -p "$OUT"

SUBF=""
if [[ -z "${NO_SUBS:-}" ]]; then
  ASS="${SUBS:-$OUT/captions.ass}"
  [[ -f "$ASS" ]] || python3 "$DIR/captions.py" "$IN" "$ASS" --model "${MODEL:-medium}"
  SUBF=",subtitles='${ASS//\'/\\\'}'"
  echo "ملف الترجمة: $ASS (تقدر تعدّل النص فيه وتعيد التشغيل بـ SUBS=)"
fi

FULL="$OUT/full_vertical.mp4"
ffmpeg -y -v error -stats -i "$IN" -filter_complex \
  "[0:v]scale=1080:1920:force_original_aspect_ratio=increase,crop=1080:1920,boxblur=25:2,eq=brightness=-0.15[bg]; \
   [0:v]scale=1080:-2[fg]; [bg][fg]overlay=(W-w)/2:(H-h)/2${SUBF},format=yuv420p[v]" \
  -map "[v]" -map 0:a? -c:v libx264 -preset medium -crf 20 -r 30 \
  -c:a aac -b:a 160k -af loudnorm=I=-14:TP=-1.5 -movflags +faststart "$FULL"

# تقسيم دقيق: كل مقطع يبدأ وينتهي بالضبط على الثانية المطلوبة
DUR=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$FULL" | cut -d. -f1)
i=1
for ((s=0; s<=DUR; s+=LEN)); do
  (( DUR - s < 3 && s > 0 )) && break   # تجاهل ذيل أقصر من 3 ثواني
  P="$OUT/part_$(printf %02d $i).mp4"
  ffmpeg -y -v error -ss "$s" -i "$FULL" -t "$LEN" -c:v libx264 -preset medium -crf 20 \
    -c:a aac -b:a 160k -movflags +faststart "$P"
  echo "تم: $P"; i=$((i+1))
done
