"""Crea le immagini di riferimento (512x512, fondo bianco) per ComfyUI dalle icone SVG.

Uso (serve cairosvg): python tools/ui/comfy/make_refs.py
Scrive tools/ui/comfy/refs/<nome>.png per le icone elencate in icon_list.py.
"""
import io
import os
import sys

import cairosvg
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, HERE)
from icon_list import AI_ICONS  # noqa: E402

SIZE = 512
ICON = 400  # l'icona occupa ~80% dell'immagine, come nelle prove di Mauro


def main():
    out_dir = os.path.join(HERE, "refs")
    os.makedirs(out_dir, exist_ok=True)
    for name in AI_ICONS:
        svg = os.path.join(ROOT, "assets", "ui", "icons", name + ".svg")
        png = cairosvg.svg2png(url=svg, output_width=ICON, output_height=ICON)
        icon = Image.open(io.BytesIO(png)).convert("RGBA")
        bg = Image.new("RGBA", (SIZE, SIZE), (255, 255, 255, 255))
        off = (SIZE - ICON) // 2
        bg.alpha_composite(icon, (off, off))
        bg.convert("RGB").save(os.path.join(out_dir, name + ".png"))
    print("refs:", len(AI_ICONS))


if __name__ == "__main__":
    main()
