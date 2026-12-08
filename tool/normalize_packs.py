"""Re-levels voice pack zips that are already built, without spending
ElevenLabs credits:  python tool/normalize_packs.py in/*.zip out/"""
import sys
import tempfile
import zipfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from make_pack import normalize  # noqa: E402

out = Path(sys.argv[-1])
out.mkdir(parents=True, exist_ok=True)
for z in sys.argv[1:-1]:
    with tempfile.TemporaryDirectory() as d:
        zipfile.ZipFile(z).extractall(d)
        files = sorted(Path(d).glob("*.mp3"))
        for f in files:
            normalize(f)
        target = out / Path(z).name
        with zipfile.ZipFile(target, "w", zipfile.ZIP_DEFLATED) as w:
            for f in files:
                w.write(f, f.name)
        print(f"{target}: {len(files)} clips")
