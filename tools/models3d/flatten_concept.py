"""Rifa' un'immagine di concetto gia' scelta in stile piu' semplice (colori piatti, niente riflessi).

Parte dall'immagine scelta, quindi l'edificio resta lo stesso; cambia solo la resa.
Uso (da K:\\GameGodot, ComfyUI aperto):
  python tools\\models3d\\flatten_concept.py casa_base_s0022 fabbrica_base_s0022
Le immagini finiscono in output\\incremetropolis_3d_flat\\.
"""
import os
import sys
import time
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "ui", "comfy"))
import run_icons as ri  # noqa: E402

SRC = os.path.join(os.environ.get("LOCALAPPDATA", ""), "Comfy-Desktop", "ComfyUI-Shared",
                   "output", "incremetropolis_3d_v3")
ri.SUBFOLDER = "incremetropolis_3d_flat"
ri.PROMPT = (
    "Redraw this exact same building as a simple low-poly 3D game asset: same shape, same "
    "layout, same main colors, but made of clean flat boxes and simple shapes with sharp "
    "edges, solid flat colors, no gradients, no reflections, no glossy surfaces, no texture "
    "noise, soft even light. Keep the thin neon accent strips. Plain pure white background, "
    "no text."
)
ri.NEGATIVE = ("photo, realistic, glossy, reflections, gradients, noise, grain, text, "
               "letters, watermark, blurry, extra objects, background scenery")


def main():
    names = sys.argv[1:]
    if not names:
        sys.exit(__doc__)
    try:
        urllib.request.urlopen(ri.SERVER + "/system_stats", timeout=5)
    except Exception:
        sys.exit("ComfyUI non risponde su " + ri.SERVER + ": aprilo e riprova.")
    t0 = time.time()
    for i, n in enumerate(names, 1):
        img = ri.upload(os.path.join(SRC, n + "_00001_.png"))
        st = ri.wait(ri.queue(ri.graph(img, n + "_flat", False, 1234)))
        print("[%d/%d] %s: %s (%.0f s)" % (i, len(names), n, st, time.time() - t0), flush=True)


if __name__ == "__main__":
    main()
