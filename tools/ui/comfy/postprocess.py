"""Dalle immagini di ComfyUI alle icone del gioco.

Toglie il fondo bianco (solo il bianco collegato ai bordi, cosi' le parti chiare
dentro l'icona restano), ritaglia, centra in un quadrato e salva a 128x128 in
assets/ui/icons_ai/<nome>.png. Ui.icon() usa queste PNG quando ci sono.

Uso: python tools/ui/comfy/postprocess.py <cartella con <nome>_00001_.png>
Serve: Pillow, numpy, scipy.
"""
import glob
import os
import re
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
OUT = os.path.join(ROOT, "assets", "ui", "icons_ai")
SIZE = 128
PAD = 4


def cut(path):
    im = np.asarray(Image.open(path).convert("RGB")).astype(np.float32)
    # distanza dal bianco: 0 = bianco pieno
    dist = 255.0 - im.min(axis=2)
    near = dist < 24
    lab, _ = ndimage.label(near)
    border = np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))
    bg = np.isin(lab, border[border > 0])
    # bordo morbido: alpha cresce con la distanza dal bianco vicino al fondo
    edge = ndimage.binary_dilation(bg, iterations=2) & ~bg
    alpha = np.where(bg, 0.0, 255.0)
    alpha[edge] = np.clip(dist[edge] / 60.0, 0, 1) * 255.0
    rgba = np.dstack([im, alpha]).astype(np.uint8)
    img = Image.fromarray(rgba, "RGBA")
    box = img.getbbox()
    if box:
        img = img.crop(box)
    side = max(img.size)
    sq = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    sq.alpha_composite(img, ((side - img.width) // 2, (side - img.height) // 2))
    inner = SIZE - 2 * PAD
    sq = sq.resize((inner, inner), Image.LANCZOS)
    out = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    out.alpha_composite(sq, (PAD, PAD))
    return out


def main():
    src = sys.argv[1]
    os.makedirs(OUT, exist_ok=True)
    done = 0
    for p in sorted(glob.glob(os.path.join(src, "*.png"))):
        m = re.match(r"(.+?)_\d{5}_\.png$", os.path.basename(p))
        if not m:
            continue
        cut(p).save(os.path.join(OUT, m.group(1) + ".png"))
        done += 1
    print("icone:", done, "->", OUT)


if __name__ == "__main__":
    main()
