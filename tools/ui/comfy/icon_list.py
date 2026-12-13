"""Icone che ricevono la versione "ricca" fatta con ComfyUI.

Le icone di comando (chiudi, menu, frecce, lucchetto, viste...) restano SVG:
sono simboli piccoli e devono restare nitidi.
"""
AI_ICONS = [
    # strumenti (gli edifici usano le miniature dei modelli 3D veri, scripts/ui/thumbs.gd)
    "bulldozer",
    # risorse e progressione
    "coins", "materials", "energy", "residents", "happiness", "tokens",
    "specpoints", "prestige", "achievements", "objectives",
    # regioni
    "plains", "coast", "mountains", "hills",
    # specializzazioni
    "green", "industrial", "tourist",
    # minigiochi
    "mg_catch", "mg_traffic", "mg_pipes", "mg_blackout", "mg_match3",
    "mg_lottery", "mg_plan", "mg_wheel", "mg_drone", "mg_bike",
]

# 6 icone di tipi diversi per il primo giro di prova
TEST_ICONS = ["coins", "energy", "achievements", "plains", "green", "mg_drone"]
