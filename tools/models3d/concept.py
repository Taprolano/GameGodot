"""Crea con Qwen-Image-Edit (ComfyUI aperto sul PC) le immagini di partenza dei modelli 3D.

Parte da un'immagine bianca, quindi il disegno e' nuovo (non copia nessun modello).
Le immagini finiscono in output\\incremetropolis_3d\\<nome>_sNNNN_00001_.png.

Uso (da K:\\GameGodot, con ComfyUI aperto):
  python tools\\models3d\\concept.py segheria_base            -> 4 varianti (semi diversi)
  python tools\\models3d\\concept.py segheria_base --seeds 7,8

Serve solo Python 3.
"""
import argparse
import os
import struct
import sys
import time
import urllib.request
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "ui", "comfy"))
import run_icons as ri  # noqa: E402

ri.SUBFOLDER = "incremetropolis_3d"
SIZE = 1024

STYLE = (
    "A single stylized 3D game building on its own square lot, isometric three-quarter "
    "view from above, the whole building visible and centered, soft even studio light, "
    "bright cheerful colors, clean simple shapes with some small details, plain pure "
    "white background, no ground plane, no shadow on the background, no text, no people."
)

CONCEPTS = {
    "segheria_base": "A modern industrial sawmill: a steel-clad warehouse with a low pitched "
                     "metal roof and a large roll-up door, a conveyor belt carrying logs into the "
                     "building, a yard with stacked logs and wrapped packages of sawn lumber on "
                     "pallets, a small yellow forklift.",
}

NEGATIVE = ("photo, realistic, text, letters, watermark, blurry, people, cars, "
            "several buildings, landscape, background scenery, frame, border, cut off")


def white_png(path):
    raw = b"".join(b"\x00" + b"\xff" * (SIZE * 3) for _ in range(SIZE))
    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", SIZE, SIZE, 8, 2, 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("name", choices=sorted(CONCEPTS))
    ap.add_argument("--seeds", default="11,22,33,44")
    a = ap.parse_args()
    try:
        urllib.request.urlopen(ri.SERVER + "/system_stats", timeout=5)
    except Exception:
        sys.exit("ComfyUI non risponde su " + ri.SERVER + ": aprilo e riprova.")
    blank = os.path.join(HERE, "blank.png")
    if not os.path.exists(blank):
        white_png(blank)
    img = ri.upload(blank)
    ri.PROMPT = CONCEPTS[a.name] + " " + STYLE
    ri.NEGATIVE = NEGATIVE
    seeds = [int(s) for s in a.seeds.split(",")]
    t0 = time.time()
    for i, s in enumerate(seeds, 1):
        pid = ri.queue(ri.graph(img, "%s_s%04d" % (a.name, s), False, s))
        st = ri.wait(pid)
        print("[%d/%d] seme %d: %s (%.0f s)" % (i, len(seeds), s, st, time.time() - t0), flush=True)
    print("Fatto. Immagini in output\\" + ri.SUBFOLDER)


if __name__ == "__main__":
    main()
