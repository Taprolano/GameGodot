"""Manda a ComfyUI (gia' aperto sul PC) le icone da rifare in stile pseudo-3D low-poly.

Usa lo stesso flusso delle prove di Mauro (Qwen-Image-Edit 2511 int8), cambia solo
il testo del prompt. Le immagini finiscono nella cartella output di ComfyUI, in
incremetropolis_lowpoly/<nome>_00001_.png.

Uso (da K:\\GameGodot, con ComfyUI aperto):
  python tools\\ui\\comfy\\run_icons.py            -> le 6 icone di prova
  python tools\\ui\\comfy\\run_icons.py --all      -> tutte le 40 icone
  python tools\\ui\\comfy\\run_icons.py --lora     -> usa il LoRA Lightning (4 passi)
  python tools\\ui\\comfy\\run_icons.py --only coins,house

Serve solo Python 3 (nessun pacchetto in piu').
"""
import argparse
import json
import os
import sys
import time
import urllib.request
import uuid

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from icon_list import AI_ICONS, TEST_ICONS  # noqa: E402

SERVER = "http://127.0.0.1:8188"
SUBFOLDER = "incremetropolis_lowpoly"
UNET = "qwen_image_edit_2511_int8_convrot.safetensors"
CLIP = "qwen_2.5_vl_7b_fp8_scaled.safetensors"
VAE = "qwen_image_vae.safetensors"
LORA = "Qwen-Image-Edit-2511-Lightning-4steps-V1.0-bf16.safetensors"

PROMPT = (
    "Turn this flat game icon into a pseudo-3D low-poly game icon: the same object "
    "built from simple faceted polygons with flat shading, seen from a slight "
    "three-quarter top view, soft light from the top left. Keep the same object, "
    "the same colors and a clean readable silhouette. Plain pure white background, "
    "no shadow on the background. No text, no letters, no extra objects."
)
NEGATIVE = (
    "photo, realistic, smooth surfaces, text, letters, watermark, blurry, "
    "extra objects, background scenery, frame, border"
)


def upload(path):
    boundary = uuid.uuid4().hex
    name = os.path.basename(path)
    with open(path, "rb") as f:
        data = f.read()
    body = b"".join([
        b"--" + boundary.encode() + b"\r\n",
        b'Content-Disposition: form-data; name="image"; filename="' + name.encode() + b'"\r\n',
        b"Content-Type: image/png\r\n\r\n", data, b"\r\n",
        b"--" + boundary.encode() + b"\r\n",
        b'Content-Disposition: form-data; name="subfolder"\r\n\r\n' + SUBFOLDER.encode() + b"\r\n",
        b"--" + boundary.encode() + b"\r\n",
        b'Content-Disposition: form-data; name="overwrite"\r\n\r\ntrue\r\n',
        b"--" + boundary.encode() + b"--\r\n",
    ])
    req = urllib.request.Request(SERVER + "/upload/image", data=body,
                                 headers={"Content-Type": "multipart/form-data; boundary=" + boundary})
    with urllib.request.urlopen(req) as r:
        res = json.loads(r.read())
    return (res["subfolder"] + "/" if res.get("subfolder") else "") + res["name"]


def graph(image, name, lora, seed):
    model = ["1", 0]
    g = {
        "1": {"class_type": "UNETLoader", "inputs": {"unet_name": UNET, "weight_dtype": "default"}},
        "2": {"class_type": "CLIPLoader", "inputs": {"clip_name": CLIP, "type": "qwen_image", "device": "default"}},
        "3": {"class_type": "VAELoader", "inputs": {"vae_name": VAE}},
        "4": {"class_type": "LoadImage", "inputs": {"image": image}},
        "5": {"class_type": "VAEEncode", "inputs": {"pixels": ["4", 0], "vae": ["3", 0]}},
        "6": {"class_type": "TextEncodeQwenImageEditPlus",
              "inputs": {"clip": ["2", 0], "image1": ["4", 0], "prompt": PROMPT}},
        "7": {"class_type": "TextEncodeQwenImageEditPlus",
              "inputs": {"clip": ["2", 0], "image1": ["4", 0], "prompt": NEGATIVE}},
        "8": {"class_type": "ReferenceLatent", "inputs": {"conditioning": ["6", 0], "latent": ["5", 0]}},
        "9": {"class_type": "ReferenceLatent", "inputs": {"conditioning": ["7", 0], "latent": ["5", 0]}},
        "13": {"class_type": "VAEDecode", "inputs": {"samples": ["12", 0], "vae": ["3", 0]}},
        "14": {"class_type": "SaveImage", "inputs": {"images": ["13", 0], "filename_prefix": SUBFOLDER + "/" + name}},
    }
    if lora:
        g["15"] = {"class_type": "LoraLoaderModelOnly",
                   "inputs": {"model": model, "lora_name": LORA, "strength_model": 1.0}}
        model = ["15", 0]
    g["10"] = {"class_type": "ModelSamplingAuraFlow", "inputs": {"model": model, "shift": 3.1}}
    g["11"] = {"class_type": "CFGNorm", "inputs": {"model": ["10", 0], "strength": 1.0}}
    g["12"] = {"class_type": "KSampler", "inputs": {
        "model": ["11", 0], "positive": ["8", 0], "negative": ["9", 0], "latent_image": ["5", 0],
        "seed": seed, "steps": 4 if lora else 20, "cfg": 1.0 if lora else 4.0,
        "sampler_name": "euler", "scheduler": "simple", "denoise": 1.0}}
    return g


def queue(g):
    req = urllib.request.Request(SERVER + "/prompt", data=json.dumps({"prompt": g}).encode(),
                                 headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(req) as r:
        return json.loads(r.read())["prompt_id"]


def wait(pid):
    while True:
        with urllib.request.urlopen(SERVER + "/history/" + pid) as r:
            h = json.loads(r.read())
        if pid in h:
            st = h[pid].get("status", {})
            return st.get("status_str", "success")
        time.sleep(3)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--all", action="store_true")
    ap.add_argument("--only", default="")
    ap.add_argument("--lora", action="store_true")
    ap.add_argument("--seed", type=int, default=1234)
    a = ap.parse_args()
    names = AI_ICONS if a.all else (a.only.split(",") if a.only else TEST_ICONS)
    try:
        urllib.request.urlopen(SERVER + "/system_stats", timeout=5)
    except Exception:
        sys.exit("ComfyUI non risponde su " + SERVER + ": aprilo e riprova.")
    t0 = time.time()
    for i, n in enumerate(names, 1):
        img = upload(os.path.join(HERE, "refs", n + ".png"))
        pid = queue(graph(img, n, a.lora, a.seed))
        st = wait(pid)
        print("[%d/%d] %s: %s (%.0f s dall'inizio)" % (i, len(names), n, st, time.time() - t0), flush=True)
    print("Fatto. Immagini in output\\" + SUBFOLDER)


if __name__ == "__main__":
    main()
