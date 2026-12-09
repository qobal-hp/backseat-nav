"""Turns raw iPhone screenshots into App Store images (6.9", 1320x2868).

Usage: python3 tool/store/make_shots.py <in_dir> <out_dir>
Screenshots in <in_dir> are used in name order, one caption each.
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

W, H = 1320, 2868
GROUND = (255, 246, 229)
INK = (27, 31, 59)
COLORS = [(255, 201, 60), (255, 107, 74), (120, 220, 180), (130, 170, 255)]
CAPTIONS = [
    "Your GPS,\nbut funnier",
    "Real turns.\nRidiculous voices.",
    "Try every voice\nbefore you download",
    "Unlock the whole\nbackseat",
]
FONT = Path(__file__).parent / "fonts" / "LilitaOne-Regular.ttf"


def shot(src: Path, caption: str, color, out: Path) -> None:
    img = Image.new("RGB", (W, H), GROUND)
    d = ImageDraw.Draw(img)
    # Coloured band behind the headline.
    d.rectangle([0, 0, W, 760], fill=color)
    font = ImageFont.truetype(str(FONT), 128)
    d.multiline_text((W // 2, 400), caption, font=font, fill=INK,
                     anchor="mm", align="center", spacing=24)

    phone = Image.open(src).convert("RGB")
    pw = 1000
    ph = round(phone.height * pw / phone.width)
    maxh = H - 640 - 120
    if ph > maxh:
        ph = maxh
        pw = round(phone.width * ph / phone.height)
    phone = phone.resize((pw, ph), Image.LANCZOS)
    x, y = (W - pw) // 2, 640
    r, border, off = 70, 14, 26
    # Sticker look: hard offset shadow, thick ink outline, rounded corners.
    d.rounded_rectangle([x - border + off, y - border + off,
                         x + pw + border + off, y + ph + border + off],
                        r + border, fill=INK)
    d.rounded_rectangle([x - border, y - border, x + pw + border, y + ph + border],
                        r + border, fill=INK)
    mask = Image.new("L", (pw, ph), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, pw, ph], r, fill=255)
    img.paste(phone, (x, y), mask)
    img.save(out, "PNG")


def main() -> None:
    src, dst = Path(sys.argv[1]), Path(sys.argv[2])
    dst.mkdir(parents=True, exist_ok=True)
    files = sorted(p for p in src.iterdir()
                   if p.suffix.lower() in {".png", ".jpg", ".jpeg"})
    for i, f in enumerate(files):
        shot(f, CAPTIONS[i % len(CAPTIONS)], COLORS[i % len(COLORS)],
             dst / f"store_{i + 1}.png")
        print("wrote", dst / f"store_{i + 1}.png")


if __name__ == "__main__":
    main()
