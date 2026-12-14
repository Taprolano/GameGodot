"""Crea con Qwen-Image-Edit (ComfyUI aperto sul PC) le immagini di partenza dei modelli 3D.

Parte da un'immagine bianca, quindi il disegno e' nuovo (non copia nessun modello).
Le immagini finiscono in output\\incremetropolis_3d_v3\\<nome>_sNNNN_00001_.png.

Uso (da K:\\GameGodot, con ComfyUI aperto):
  python tools\\models3d\\concept.py all                -> tutti gli edifici, 3 varianti
  python tools\\models3d\\concept.py casa_base negozio_base --seeds 7,8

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

ri.SUBFOLDER = "incremetropolis_3d_v3"
SIZE = 1024

STYLE = (
    "A single stylized 3D game {kind} on its own square lot, modern and realistic in "
    "shape, isometric three-quarter view from above, the whole lot visible and centered, "
    "soft even studio light. Vivid saturated colors, the main color is {color}, with a "
    "subtle cyberpunk touch: a few thin glowing neon accent strips and small screens. "
    "Clean shapes with details built into the {kind} itself. One compact {kind}: no "
    "small loose objects around it, no vehicles, no crates, no furniture. Plain pure white "
    "background, no shadow on the background, no text, no letters, no people."
)

# descrizioni confermate da Mauro il 13 dic; colore principale diverso per tipo
CONCEPTS = {
    "casa_base": ("A modern two-storey family house with a small garden and a hedge.",
                  "warm orange"),
    "negozio_base": ("A modern shop with a large glass shop window, an awning and a blank sign.",
                     "hot pink"),
    "fabbrica_base": ("A modern factory: a long industrial hall with a metal roof with a few "
                      "skylight strips, a loading dock with two roll-up doors and one short "
                      "chimney.", "golden yellow"),
    "centrale_base": ("A modern power plant: a compact turbine building with two cooling "
                      "towers releasing white steam and a small electrical substation.",
                      "electric purple"),
    "parco_base": ("A city park with NO buildings at all: a lawn, clumps of round trees, "
                   "winding paths and a small pond.", "fresh green", "park tile"),
    "campo_solare_base": ("A solar farm: neat rows of solar panels on a lawn with a small "
                          "inverter cabin.", "bright blue"),
    "torre_acqua_base": ("A modern concrete water tower with a large tank on top.", "cyan"),
    "porto_base": ("A container port lot with NO office building: half of the lot is "
                   "blue water, the other half is a concrete quay with one big gantry crane "
                   "and three tall stacks of large shipping containers.", "red"),
    "raffineria_base": ("A refinery: round storage tanks, pipes and one tall "
                        "distillation column.", "bright orange and white"),
    "piazza_base": ("A market square with market stalls with colorful awnings and a "
                    "fountain in the middle.", "sunny yellow and teal"),
    "belvedere_base": ("A glass skyscraper with an observation terrace at the top.",
                       "deep violet and blue"),
}

NEGATIVE = ("photo, realistic, text, forklift, crates, pallets, vehicles, small props, letters, watermark, blurry, people, cars, "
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
    ap.add_argument("names", nargs="+", help="nomi da CONCEPTS oppure all")
    ap.add_argument("--seeds", default="11,22,33")
    a = ap.parse_args()
    try:
        urllib.request.urlopen(ri.SERVER + "/system_stats", timeout=5)
    except Exception:
        sys.exit("ComfyUI non risponde su " + ri.SERVER + ": aprilo e riprova.")
    blank = os.path.join(HERE, "blank.png")
    if not os.path.exists(blank):
        white_png(blank)
    img = ri.upload(blank)
    names = list(CONCEPTS) if a.names == ["all"] else a.names
    for n in names:
        if n not in CONCEPTS:
            sys.exit("Nome sconosciuto: " + n)
    ri.NEGATIVE = NEGATIVE
    seeds = [int(s) for s in a.seeds.split(",")]
    jobs = [(s, n) for s in seeds for n in names]  # prima un'immagine per edificio, poi le altre
    t0 = time.time()
    for i, (s, n) in enumerate(jobs, 1):
        desc, color = CONCEPTS[n][:2]
        kind = CONCEPTS[n][2] if len(CONCEPTS[n]) > 2 else "building"
        ri.PROMPT = desc + " " + STYLE.format(color=color, kind=kind)
        pid = ri.queue(ri.graph(img, "%s_s%04d" % (n, s), False, s))
        st = ri.wait(pid)
        print("[%d/%d] %s seme %d: %s (%.0f s)" % (i, len(jobs), n, s, st, time.time() - t0), flush=True)
    print("Fatto. Immagini in output\\" + ri.SUBFOLDER)


if __name__ == "__main__":
    main()
