"""Cuts a master recording (all 196 clips back to back) into a pack zip,
using tool/voice_lines/cues_<pack>.txt ("key,start_sample,length;...").

    python tool/split_master.py harley_grandpa master.mp3 out/
"""
import subprocess
import sys
import tempfile
import wave
import zipfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from make_pack import normalize  # noqa: E402

pack, master, out = sys.argv[1], sys.argv[2], Path(sys.argv[3])
out.mkdir(parents=True, exist_ok=True)
cues = (Path(__file__).parent / "voice_lines" / f"cues_{pack}.txt").read_text().strip()

with tempfile.TemporaryDirectory() as d:
    d = Path(d)
    wav = d / "master.wav"
    # The cues count samples at 44.1 kHz mono.
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", master,
                    "-ar", "44100", "-ac", "1", str(wav)], check=True)
    clips = []
    with wave.open(str(wav), "rb") as w:
        params = w.getparams()
        for item in cues.split(";"):
            key, start, n = item.split(",")
            w.setpos(int(start))
            frames = w.readframes(int(n))
            cw = d / f"{key}.wav"
            with wave.open(str(cw), "wb") as o:
                o.setparams(params)
                o.writeframes(frames)
            mp3 = d / f"{key}.mp3"
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(cw),
                            "-b:a", "128k", str(mp3)], check=True)
            normalize(mp3)
            clips.append(mp3)
    zpath = out / f"{pack}.zip"
    with zipfile.ZipFile(zpath, "w", zipfile.ZIP_DEFLATED) as z:
        for f in clips:
            z.write(f, f.name)
    print(f"{zpath}: {len(clips)} clips")
