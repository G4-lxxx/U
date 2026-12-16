#!/usr/bin/env python3
"""يفرّغ الكلام العربي من الفيديو ويطلع ملف ترجمة ASS بستايل تيك توك.

الاستخدام: python3 captions.py input.mp4 out.ass [--model medium] [--words 4]
"""
import argparse
import subprocess

import numpy as np

from faster_whisper import WhisperModel

HEADER = """[Script Info]
ScriptType: v4.00+
PlayResX: 1080
PlayResY: 1920
WrapStyle: 0

[V4+ Styles]
Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding
Style: TT,Noto Naskh Arabic,84,&H00FFFFFF,&H0000FFFF,&H00000000,&H96000000,-1,0,0,0,100,100,0,0,1,6,3,2,70,70,560,178

[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
"""


def ts(t: float) -> str:
    cs = int(round(t * 100))
    h, cs = divmod(cs, 360000)
    m, cs = divmod(cs, 6000)
    s, cs = divmod(cs, 100)
    return f"{h}:{m:02d}:{s:02d}.{cs:02d}"


def load_audio(path: str) -> np.ndarray:
    """يفك الصوت بـ ffmpeg إلى 16kHz mono (بدون الاعتماد على PyAV)."""
    raw = subprocess.run(
        ["ffmpeg", "-v", "error", "-i", path, "-vn", "-ac", "1", "-ar", "16000",
         "-f", "s16le", "-"], check=True, capture_output=True).stdout
    return np.frombuffer(raw, np.int16).astype(np.float32) / 32768.0


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("video")
    ap.add_argument("out")
    ap.add_argument("--model", default="medium")
    ap.add_argument("--words", type=int, default=4, help="عدد الكلمات في كل سطر")
    a = ap.parse_args()

    model = WhisperModel(a.model, device="cpu", compute_type="int8")
    segments, _ = model.transcribe(load_audio(a.video), language="ar", word_timestamps=True,
                                   vad_filter=True)
    words = [w for seg in segments for w in (seg.words or [])]

    lines = []
    chunk = []
    for w in words:
        chunk.append(w)
        ends_sentence = w.word.strip().endswith((".", "،", "!", "؟", "?"))
        if len(chunk) >= a.words or ends_sentence:
            lines.append(chunk)
            chunk = []
    if chunk:
        lines.append(chunk)

    with open(a.out, "w", encoding="utf-8") as f:
        f.write(HEADER)
        for i, ln in enumerate(lines):
            start = ln[0].start
            end = ln[-1].end
            if i + 1 < len(lines):  # يمد السطر لين يبدأ اللي بعده (بحد أقصى 0.6 ث)
                end = min(max(end, lines[i + 1][0].start), end + 0.6)
            text = " ".join(w.word.strip() for w in ln).strip(" .،")
            # \fad = ظهور واختفاء ناعم، \t = تكبير خفيف عند الظهور
            fx = r"{\fad(80,60)\fscx92\fscy92\t(0,120,\fscx100\fscy100)}"
            f.write(f"Dialogue: 0,{ts(start)},{ts(end)},TT,,0,0,0,,{fx}{text}\n")
    print(f"{len(lines)} سطر ترجمة → {a.out}")


if __name__ == "__main__":
    main()
