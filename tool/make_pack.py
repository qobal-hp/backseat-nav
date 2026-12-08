"""Builds one voice pack zip from tool/voice_lines/<pack>.json with the
ElevenLabs API. Used by .github/workflows/voice-packs.yml.

    ELEVENLABS_API_KEY=... python tool/make_pack.py tool/voice_lines/worried_mom.json out/

Writes out/<pack>.zip with one <file_prefix><key>.mp3 per line. One take per
line. Retries rate limits and server errors; stops on anything else so a bad
key or voice id never burns credits line after line.
"""
import json
import os
import subprocess
import sys
import time
import zipfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from urllib import request, error

API = "https://api.elevenlabs.io/v1/text-to-speech/{voice}?output_format=mp3_44100_128"


def speak(key: str, voice: str, model: str, text: str) -> bytes:
    body = json.dumps({"text": text, "model_id": model}).encode()
    for attempt in range(6):
        req = request.Request(
            API.format(voice=voice),
            data=body,
            headers={
                "xi-api-key": os.environ["ELEVENLABS_API_KEY"],
                "Content-Type": "application/json",
                "Accept": "audio/mpeg",
            },
        )
        try:
            with request.urlopen(req, timeout=120) as r:
                return r.read()
        except error.HTTPError as e:
            if e.code in (429, 500, 502, 503, 504):
                time.sleep(5 * (attempt + 1))
                continue
            raise SystemExit(f"{key}: HTTP {e.code} {e.read()[:300]!r}")
        except (error.URLError, TimeoutError):
            time.sleep(5 * (attempt + 1))
    raise SystemExit(f"{key}: gave up after retries")


def normalize(f: Path) -> None:
    """Brings a clip to -14 LUFS, peaks under -1 dBTP, so every voice plays
    as loud as a phone's own navigation prompts."""
    tmp = f.with_suffix(".norm.mp3")
    subprocess.run(
        ["ffmpeg", "-v", "error", "-y", "-i", str(f),
         "-af", "loudnorm=I=-14:TP=-1:LRA=11,aresample=44100",
         "-ac", "1", "-b:a", "128k", str(tmp)],
        check=True,
    )
    tmp.replace(f)


def main() -> None:
    spec = json.loads(Path(sys.argv[1]).read_text())
    out = Path(sys.argv[2])
    clips = out / spec["pack"]
    clips.mkdir(parents=True, exist_ok=True)
    prefix = spec.get("file_prefix", "")
    lines = spec["lines"]
    print(f"{spec['pack']}: {len(lines)} lines, "
          f"{sum(len(t) for t in lines.values())} characters")

    def one(item):
        key, text = item
        f = clips / f"{prefix}{key}.mp3"
        if not f.exists():
            f.write_bytes(speak(key, spec["voice_id"], spec["model_id"], text))
        return key

    # The first line alone, so a bad key or voice fails before spending more.
    items = list(lines.items())
    one(items[0])
    with ThreadPoolExecutor(max_workers=3) as pool:
        for n, key in enumerate(pool.map(one, items[1:]), 2):
            if n % 25 == 0:
                print(f"  {n}/{len(items)}")

    for f in sorted(clips.glob("*.mp3")):
        normalize(f)

    zpath = out / f"{spec['pack']}.zip"
    with zipfile.ZipFile(zpath, "w", zipfile.ZIP_DEFLATED) as z:
        for f in sorted(clips.glob("*.mp3")):
            z.write(f, f.name)
    print(f"wrote {zpath} ({zpath.stat().st_size // 1024} KB)")


if __name__ == "__main__":
    main()
