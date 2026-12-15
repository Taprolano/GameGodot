"""Aggiunge il contorno scuro (#2B3440) alle icone 3D renderizzate da
tools/models3d/blocks/icone.py e le salva a 128x128 in assets/ui/icons_3d/.

Uso: python contorno_icone.py <cartella_render> <cartella_uscita>
"""
import os
import sys

from PIL import Image, ImageFilter

INK = (43, 52, 64, 255)


def outline(img, width=7):
    a = img.getchannel("A").point(lambda v: 255 if v > 40 else 0)
    grown = a.filter(ImageFilter.MaxFilter(width * 2 + 1))
    grown = grown.filter(ImageFilter.GaussianBlur(0.8))
    canvas = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ink = Image.new("RGBA", img.size, INK)
    canvas.paste(ink, (0, 0), grown)
    canvas.alpha_composite(img)
    return canvas


def main():
    src, dst = sys.argv[1], sys.argv[2]
    os.makedirs(dst, exist_ok=True)
    for f in sorted(os.listdir(src)):
        if not f.endswith(".png"):
            continue
        img = Image.open(os.path.join(src, f)).convert("RGBA")
        pad = 16   # spazio per il contorno
        big = Image.new("RGBA", (img.width + pad * 2, img.height + pad * 2), (0, 0, 0, 0))
        big.paste(img, (pad, pad))
        out = outline(big).resize((128, 128), Image.LANCZOS)
        out.save(os.path.join(dst, f))
        print("fatta", f)


if __name__ == "__main__":
    main()
