"""Lays stadium crowd sound under every clip of a pack: a quiet crowd bed
under each line, and a cheer that swells after the big moments.

    python tool/add_crowd.py in/sports_announcer.zip bed.mp3 cheer.mp3 out/
"""
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from make_pack import normalize  # noqa: E402

# Lines that end on a big moment get a cheer after them.
CHEER = {
    "route_start", "destination_now", "destination_left_now",
    "destination_right_now", "turn_sharp_left_now", "turn_sharp_right_now",
    "turn_u_turn_now", "roundabout_u_turn_now", "traffic_clearing",
    "gps_restored", "switched_faster_route", "turn_left_now", "turn_right_now",
}
# Distance prefixes run straight into the next clip, so they stay dry.
DRY_PREFIX = ("dist_", "then")


def duration(f: Path) -> float:
    out = subprocess.run(
        ["ffprobe", "-v", "error", "-show_entries", "format=duration",
         "-of", "csv=p=0", str(f)], capture_output=True, text=True, check=True)
    return float(out.stdout.strip())


def mix(clip: Path, bed: str, cheer: str, out: Path) -> None:
    d = duration(clip)
    if clip.stem.startswith(DRY_PREFIX):
        subprocess.run(["cp", str(clip), str(out)], check=True)
        return
    big = clip.stem in CHEER
    tail = 2.2 if big else 0.25
    total = d + tail
    # The bed loops under the whole clip at a low level, fading in and out.
    chain = (
        f"[1:a]aloop=loop=-1:size=2e9,atrim=0:{total:.2f},volume=0.16,"
        f"afade=t=in:d=0.2,afade=t=out:st={max(total - 0.4, 0):.2f}:d=0.4[bed];"
        f"[0:a]apad=pad_dur={tail:.2f}[v];"
    )
    if big:
        chain += (
            f"[2:a]volume=0.55,adelay={int(max(d - 0.6, 0) * 1000)}:all=1,"
            f"atrim=0:{total:.2f},afade=t=out:st={max(total - 0.6, 0):.2f}:d=0.6[ch];"
            "[v][bed][ch]amix=inputs=3:duration=first:normalize=0[m]"
        )
        inputs = ["-i", str(clip), "-i", bed, "-i", cheer]
    else:
        chain += "[v][bed]amix=inputs=2:duration=first:normalize=0[m]"
        inputs = ["-i", str(clip), "-i", bed]
    subprocess.run(
        ["ffmpeg", "-v", "error", "-y", *inputs, "-filter_complex", chain,
         "-map", "[m]", "-ac", "1", "-ar", "44100", "-b:a", "128k", str(out)],
        check=True)
    normalize(out)


def main() -> None:
    src, bed, cheer, out = sys.argv[1], sys.argv[2], sys.argv[3], Path(sys.argv[4])
    out.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as d:
        d = Path(d)
        zipfile.ZipFile(src).extractall(d / "in")
        (d / "mixed").mkdir()
        clips = sorted((d / "in").glob("*.mp3"))
        for c in clips:
            mix(c, bed, cheer, d / "mixed" / c.name)
        target = out / Path(src).name
        with zipfile.ZipFile(target, "w", zipfile.ZIP_DEFLATED) as z:
            for f in sorted((d / "mixed").glob("*.mp3")):
                z.write(f, f.name)
        print(f"{target}: {len(clips)} clips")


if __name__ == "__main__":
    main()
