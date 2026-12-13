"""Genera le icone dell'interfaccia dall'appendice A del brief UI.

Uso (dalla cartella del progetto):  python3 tools/ui/make_icons.py

Scrive:
- assets/ui/icons/<chiave>.svg   un file SVG per icona (riferimento, anche per ComfyUI)
- scripts/ui/icon_data.gd        le stesse icone come testo, che il gioco rasterizza
                                 alla misura che serve (nitide a ogni risoluzione)
"""
import json, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
from icons_src import I, GROUPS  # noqa: E402

def full_svg(name, size=48):
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 48 48">%s</svg>'
            % (size, size, I[name]))

out_dir = os.path.join(ROOT, "assets", "ui", "icons")
os.makedirs(out_dir, exist_ok=True)
for name in I:
    with open(os.path.join(out_dir, name + ".svg"), "w", encoding="utf-8") as f:
        f.write(full_svg(name) + "\n")

lines = [
    "## File generato da tools/ui/make_icons.py: non modificarlo a mano.",
    "## Icone dell'interfaccia (griglia 48x48) prese dall'appendice A del brief UI.",
    "",
    "const SVG := {",
]
for name in I:
    lines.append("\t%s: %s," % (json.dumps(name), json.dumps(full_svg(name), ensure_ascii=False)))
lines.append("}")
lines.append("")
lines.append("## Nome italiano di ogni icona, come nell'elenco del brief")
lines.append("const NAMES := {")
for _group, items in GROUPS:
    for key, label in items:
        lines.append("\t%s: %s," % (json.dumps(key), json.dumps(label, ensure_ascii=False)))
lines.append("}")
with open(os.path.join(ROOT, "scripts", "ui", "icon_data.gd"), "w", encoding="utf-8") as f:
    f.write("\n".join(lines) + "\n")
print("icone:", len(I))
