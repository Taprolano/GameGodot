extends Node
## Autoload "Ui": il tema unico dell'interfaccia (colori, font, forme della guida di stile)
## e qualche aiuto per costruire finestre, chip e icone sempre uguali.
## Il tema si fonde con quello predefinito, quindi vale per menu, HUD, finestre e minigiochi.
## Valori: guida di stile del brief UI e mockup del canvas di design (riferimento 1600x900).

const IconData = preload("res://scripts/ui/icon_data.gd")

const BevelBox = preload("res://scripts/ui/bevel_box.gd")

# ---------------------------------------------------------------- colori
# Stile "programma anni '90" (omaggio ai city builder classici): grigio in rilievo,
# angoli vivi, barre del titolo blu scuro. I nomi delle costanti restano quelli della
# prima guida di stile, così il resto del codice non cambia.
const BACKDROP := Color(0x10141CA0)
const PANEL := Color("#C0C0C0")            # grigio classico dei pannelli
const FACE := Color("#C8C8C8")             # faccia dei pulsanti
const BEVEL_LIGHT := Color("#F4F4F4")
const BEVEL_DARK := Color("#7A7A7A")
const OUTLINE := Color("#1A1A1A")
const INSET := Color("#B2B2B2")            # zone incassate (sezioni, barre)
const FIELD := Color("#E8E8E2")            # campi incassati chiari (testi lunghi)
const PANEL_BORDER := Color("#7A7A7A")
const TEXT := Color("#141414")
const TEXT2 := Color("#3C3C3C")
const WHITE := Color("#FFFFFF")
const PRIMARY := Color("#1C3F94")          # blu delle barre del titolo e del pulsante principale
const PRIMARY_DARK := Color("#0F2560")
const PRIMARY_HOVER := Color("#2A52B4")
const TITLE_BAR := Color("#1C3F94")
const TITLE_BAR2 := Color("#3A6CC8")
const SECONDARY_BORDER := Color("#7A7A7A")
const SECONDARY_HOVER := Color("#D6D6D6")
const DISABLED := Color("#B4B4B4")
const DISABLED_DARK := Color("#8C8C8C")
const DISABLED_TEXT := Color("#6A6A6A")
const POS_TEXT := Color("#0E6A2C")
const POS_FILL := Color("#3E9E58")
const POS_BG := Color("#C9E2CE")
const NEG_TEXT := Color("#A82820")
const NEG_FILL := Color("#D8574E")
const NEG_BG := Color("#EBCBC8")
const NEG_DARK := Color("#6E1A14")
const NEG_HOVER := Color("#BE3A31")
const WARN := Color("#E0A020")
const WARN_TEXT := Color("#6E4A00")
const WARN_BG := Color("#EEDDA8")
const HIGHLIGHT := Color("#FFD84D")
const PRESTIGE := Color("#6A4CC4")
const PRESTIGE_DARK := Color("#3E2A80")
const PRESTIGE_HOVER := Color("#7A5CD6")
const SELECTED_BG := Color("#A8A8A8")
const SELECTED_HOVER := Color("#D0D0D0")
const CITY_GREEN := Color("#2A7A4B")
const CITY_INDUSTRIAL := Color("#B8561A")
const CITY_TOURIST := Color("#1A7896")
const TOOLTIP_BG := Color("#FFFFE1")
const SHADOW := Color(0, 0, 0, 0)          # niente ombre morbide

# ---------------------------------------------------------------- misure
# angoli vivi ovunque: i raggi restano come costanti perché altri script li usano
const R_CHIP := 0
const R_BUTTON := 0
const R_ICON_BUTTON := 0
const R_PANEL := 0
const R_WINDOW := 0
const R_PILL := 0

# icone degli edifici (chiave del gioco -> chiave dell'icona del brief)
const BUILDING_ICON := {
	"strada": "road", "casa": "house", "negozio": "shop", "segheria": "sawmill",
	"centrale": "powerplant", "parco": "park", "campo_solare": "solarfarm",
	"torre_acqua": "watertower", "porto": "port", "raffineria": "refinery",
	"piazza": "market", "belvedere": "skyscraper",
}
const REGION_ICON := {"pianura": "plains", "costa": "coast", "montagna": "mountains", "collina": "hills"}
const SPEC_ICON := {"eco": "green", "industria": "industrial", "turismo": "tourist"}
const SPEC_COLOR := {"eco": CITY_GREEN, "industria": CITY_INDUSTRIAL, "turismo": CITY_TOURIST}
const MINIGAME_ICON := {
	"pacchi": "mg_catch", "traffico": "mg_traffic", "tubi": "mg_pipes",
	"blackout": "mg_blackout", "mercato": "mg_match3", "piano": "mg_plan",
	"drone": "mg_drone", "bici": "mg_bike",
}

var theme: Theme
var _fonts := {}
var _icons := {}


func _ready() -> void:
	theme = _build_theme()
	# Il tema si fonde con quello predefinito di Godot: così vale per ogni Control,
	# anche dentro i CanvasLayer (che non passano il tema della finestra ai figli) e nei popup.
	ThemeDB.get_default_theme().merge_with(theme)
	ThemeDB.get_default_theme().default_font = theme.default_font
	ThemeDB.get_default_theme().default_font_size = theme.default_font_size


# ---------------------------------------------------------------- font
## Font dell'interfaccia: Barlow Semi Condensed (pulito e compatto), nel peso più vicino
## a quello chiesto. Il nome della famiglia ("Fredoka", "Nunito") è rimasto dal primo tema
## ed è ignorato: tutto usa lo stesso carattere.
func font(_family: String, weight: int) -> Font:
	var file := "Regular"
	if weight >= 750:
		file = "Bold"
	elif weight >= 650:
		file = "SemiBold"
	elif weight >= 500:
		file = "Medium"
	if _fonts.has(file):
		return _fonts[file]
	var f: Font = load("res://assets/ui/fonts/BarlowSemiCondensed-%s.ttf" % file)
	_fonts[file] = f
	return f


# ---------------------------------------------------------------- icone
## Icona del brief rasterizzata alla misura voluta (in pixel della risoluzione di base)
func icon(name: String, px: int = 32) -> Texture2D:
	var key := "%s@%d" % [name, px]
	if _icons.has(key):
		return _icons[key]
	var tex: Texture2D
	# icone 3D a blocchi (tools/models3d/blocks/icone.py + tools/ui/contorno_icone.py),
	# poi la versione fatta con ComfyUI (tools/ui/comfy), se esistono
	var ai_path := "res://assets/ui/icons_3d/%s.png" % name
	if not ResourceLoader.exists(ai_path):
		ai_path = "res://assets/ui/icons_ai/%s.png" % name
	if ResourceLoader.exists(ai_path):
		var ai_img := (load(ai_path) as Texture2D).get_image()
		if ai_img.is_compressed():
			ai_img.decompress()
		ai_img.resize(px, px, Image.INTERPOLATE_LANCZOS)
		tex = ImageTexture.create_from_image(ai_img)
	else:
		if not IconData.SVG.has(name):
			push_warning("Icona mancante: " + name)
			return null
		var img := Image.new()
		img.load_svg_from_string(IconData.SVG[name], px / 48.0)
		tex = ImageTexture.create_from_image(img)
	_icons[key] = tex
	return tex


## Disegno SVG qualsiasi (per gli elementi del tema: freccia del menu, interruttore)
func svg_texture(svg: String, scale := 1.0) -> Texture2D:
	var img := Image.new()
	img.load_svg_from_string(svg, scale)
	return ImageTexture.create_from_image(img)


# ---------------------------------------------------------------- stylebox
## Riquadro piatto ad angoli vivi (chip, barre, badge). "radius" è ignorato: stile anni '90.
## "drop" aggiunge spessore al bordo inferiore, come prima.
func box(bg: Color, _radius: int, border := Color.TRANSPARENT, border_w := 0, drop := 0, drop_color := Color.TRANSPARENT) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.anti_aliasing = false
	if border_w > 0 or drop > 0:
		s.border_color = border if border_w > 0 else drop_color
		s.set_border_width_all(border_w)
		s.border_width_bottom = border_w + drop
	s.border_blend = false
	return s


## Riquadro in rilievo (o incassato) con i colori di rilievo calcolati dal fondo
func bevel(bg: Color, sunken := false, pad := Vector4(8, 6, 8, 6), outline := true, width := 2) -> StyleBox:
	var s := BevelBox.new()
	s.bg = bg
	if bg.get_luminance() > 0.45:
		s.light = bg.lerp(Color.WHITE, 0.75)
		s.dark = bg.darkened(0.42)
	else:
		s.light = bg.lightened(0.35)
		s.dark = bg.darkened(0.5)
	s.outline = OUTLINE if outline else Color.TRANSPARENT
	s.width = width
	s.sunken = sunken
	s.content_margin_left = pad.x
	s.content_margin_top = pad.y
	s.content_margin_right = pad.z
	s.content_margin_bottom = pad.w
	return s


## Pulsante nei suoi stati: in rilievo; premuto = incassato e contenuto spostato di 1 px
func _button_style(bg: Color, _dark: Color, _radius: int, pressed := false, _border_w := 2, pad_h := 14, pad_v := 4) -> StyleBox:
	var s := bevel(bg, pressed, Vector4(pad_h, pad_v, pad_h, pad_v))
	if pressed:
		s.content_margin_left += 1
		s.content_margin_top += 1
		s.content_margin_right -= 1
		s.content_margin_bottom -= 1
	return s


func panel_style(_radius := R_PANEL, bg := PANEL, pad := Vector4(12, 10, 12, 12)) -> StyleBox:
	return bevel(bg, false, pad)


func _set_button_type(t: Theme, type: String, bg: Color, hover: Color, dark: Color, text: Color, radius := R_BUTTON, pad_h := 14) -> void:
	t.set_type_variation(type, "Button")
	t.set_stylebox("normal", type, _button_style(bg, dark, radius, false, 2, pad_h))
	t.set_stylebox("hover", type, _button_style(hover, dark, radius, false, 2, pad_h))
	t.set_stylebox("pressed", type, _button_style(bg, dark, radius, true, 2, pad_h))
	t.set_stylebox("hover_pressed", type, _button_style(bg, dark, radius, true, 2, pad_h))
	t.set_stylebox("disabled", type, _button_style(DISABLED, DISABLED_DARK, radius, false, 2, pad_h))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		t.set_color(c, type, text)


# ---------------------------------------------------------------- tema
func _build_theme() -> Theme:
	var t := Theme.new()
	t.default_font = font("", 500)
	t.default_font_size = 16
	var title_f := font("", 700)

	# --- testi ---
	t.set_color("font_color", "Label", TEXT)
	t.set_constant("line_spacing", "Label", 1)
	_label_type(t, "LogoLabel", font("", 800), 104, TEXT)
	_label_type(t, "TitleLabel", title_f, 28, TEXT)          # titolo finestra
	_label_type(t, "SectionLabel", title_f, 22, TEXT)        # titolo sezione
	_label_type(t, "SubtitleLabel", title_f, 17, TEXT)       # sottotitolo
	_label_type(t, "HudNumber", font("", 700), 17, TEXT)     # numeri HUD
	_label_type(t, "BigNumber", title_f, 40, TEXT)           # numeri grandi
	_label_type(t, "StrongLabel", font("", 700), 16, TEXT)
	_label_type(t, "SmallLabel", font("", 500), 14, TEXT2)
	_label_type(t, "PositiveLabel", font("", 700), 16, POS_TEXT)
	_label_type(t, "NegativeLabel", font("", 700), 16, NEG_TEXT)
	_label_type(t, "SmallPositive", font("", 700), 14, POS_TEXT)
	_label_type(t, "ToastLabel", font("", 700), 16, WHITE)
	_label_type(t, "BadgeLabel", font("", 800), 13, WHITE)
	_label_type(t, "TickerLabel", font("", 600), 15, Color("#9CFF9C"))

	# --- pulsanti: grigio in rilievo; poi primario (blu), negativo, prestigio, potenziamento ---
	t.set_font("font", "Button", font("", 700))
	t.set_font_size("font_size", "Button", 16)
	t.set_constant("h_separation", "Button", 8)
	t.set_constant("icon_max_width", "Button", 32)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_stylebox("normal", "Button", _button_style(FACE, OUTLINE, 0))
	t.set_stylebox("hover", "Button", _button_style(SECONDARY_HOVER, OUTLINE, 0))
	t.set_stylebox("pressed", "Button", _button_style(FACE, OUTLINE, 0, true))
	t.set_stylebox("hover_pressed", "Button", _button_style(FACE, OUTLINE, 0, true))
	t.set_stylebox("disabled", "Button", _button_style(DISABLED, OUTLINE, 0))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		t.set_color(c, "Button", TEXT)
	t.set_color("font_disabled_color", "Button", DISABLED_TEXT)
	t.set_color("icon_disabled_color", "Button", Color(1, 1, 1, 0.5))
	_set_button_type(t, "PrimaryButton", PRIMARY, PRIMARY_HOVER, PRIMARY_DARK, WHITE)
	_set_button_type(t, "NegativeButton", NEG_TEXT, NEG_HOVER, NEG_DARK, WHITE)
	_set_button_type(t, "PrestigeButton", PRESTIGE, PRESTIGE_HOVER, PRESTIGE_DARK, WHITE)
	_set_button_type(t, "UpgradeButton", POS_FILL, Color("#4EB068"), POS_TEXT, WHITE, 0, 12)

	# pulsante icona della barra in alto
	t.set_type_variation("IconButton", "Button")
	t.set_stylebox("normal", "IconButton", _button_style(FACE, OUTLINE, 0, false, 2, 4, 4))
	t.set_stylebox("hover", "IconButton", _button_style(SECONDARY_HOVER, OUTLINE, 0, false, 2, 4, 4))
	t.set_stylebox("pressed", "IconButton", _button_style(FACE, OUTLINE, 0, true, 2, 4, 4))
	t.set_stylebox("hover_pressed", "IconButton", _button_style(FACE, OUTLINE, 0, true, 2, 4, 4))
	t.set_stylebox("disabled", "IconButton", _button_style(DISABLED, OUTLINE, 0, false, 2, 4, 4))

	# pulsante della barra di costruzione: in rilievo; selezionato = incassato e più scuro
	t.set_type_variation("BuildButton", "Button")
	t.set_font_size("font_size", "BuildButton", 14)
	t.set_constant("h_separation", "BuildButton", 2)
	t.set_stylebox("normal", "BuildButton", _button_style(FACE, OUTLINE, 0, false, 2, 2, 2))
	t.set_stylebox("hover", "BuildButton", _button_style(SECONDARY_HOVER, OUTLINE, 0, false, 2, 2, 2))
	var sel := _button_style(SELECTED_BG, OUTLINE, 0, true, 2, 2, 2)
	t.set_stylebox("pressed", "BuildButton", sel)
	t.set_stylebox("hover_pressed", "BuildButton", sel)
	t.set_stylebox("disabled", "BuildButton", _button_style(DISABLED, OUTLINE, 0, false, 2, 2, 2))
	# evidenziato dal tutorial: contorno giallo spesso
	t.set_type_variation("BuildButtonGlow", "BuildButton")
	var glow = _button_style(FACE, OUTLINE, 0, false, 2, 2, 2)
	glow.outline = HIGHLIGHT
	glow.outline_w = 4
	t.set_stylebox("normal", "BuildButtonGlow", glow)
	t.set_stylebox("hover", "BuildButtonGlow", glow)

	# --- menu a tendina (OptionButton) e sua lista ---
	t.set_font("font", "OptionButton", font("", 600))
	t.set_font_size("font_size", "OptionButton", 16)
	t.set_icon("arrow", "OptionButton", svg_texture('<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16" viewBox="0 0 16 16"><path d="M3 5h10l-5 6z" fill="#141414"/></svg>'))
	t.set_constant("arrow_margin", "OptionButton", 10)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		t.set_color(c, "OptionButton", TEXT)
	t.set_color("font_disabled_color", "OptionButton", DISABLED_TEXT)
	for st in ["normal", "hover", "pressed", "hover_pressed"]:
		t.set_stylebox(st, "OptionButton", _button_style(FACE if st != "hover" else SECONDARY_HOVER, OUTLINE, 0, false, 2, 10, 6))
	t.set_stylebox("panel", "PopupMenu", bevel(PANEL, false, Vector4(4, 4, 4, 4)))
	var pm_hover := box(TITLE_BAR, 0)
	pm_hover.set_content_margin_all(6)
	t.set_stylebox("hover", "PopupMenu", pm_hover)
	t.set_font("font", "PopupMenu", font("", 600))
	t.set_font_size("font_size", "PopupMenu", 16)
	t.set_color("font_color", "PopupMenu", TEXT)
	t.set_color("font_hover_color", "PopupMenu", WHITE)
	t.set_constant("v_separation", "PopupMenu", 8)
	t.set_constant("item_start_padding", "PopupMenu", 10)
	t.set_constant("item_end_padding", "PopupMenu", 10)
	t.set_icon("radio_checked", "PopupMenu", icon("check", 18))
	t.set_icon("radio_unchecked", "PopupMenu", svg_texture('<svg xmlns="http://www.w3.org/2000/svg" width="18" height="18"></svg>'))
	t.set_icon("checked", "PopupMenu", icon("check", 18))

	# --- interruttore (CheckButton) e casella (CheckBox): casella incassata bianca con la spunta ---
	var box_off := '<svg xmlns="http://www.w3.org/2000/svg" width="22" height="22"><rect x="0" y="0" width="22" height="22" fill="#F4F4F4"/><rect x="0" y="0" width="21" height="21" fill="#7A7A7A"/><rect x="1" y="1" width="20" height="20" fill="#1A1A1A"/><rect x="2" y="2" width="19" height="19" fill="#C8C8C8"/><rect x="3" y="3" width="17" height="17" fill="#FFFFFF"/></svg>'
	var box_on := box_off.replace('</svg>', '<path d="M6 11.5l3.5 3.5 7-8" fill="none" stroke="#141414" stroke-width="3" stroke-linecap="square"/></svg>')
	for type in ["CheckButton", "CheckBox"]:
		t.set_icon("checked", type, svg_texture(box_on))
		t.set_icon("unchecked", type, svg_texture(box_off))
		t.set_icon("checked_disabled", type, svg_texture(box_on))
		t.set_icon("unchecked_disabled", type, svg_texture(box_off))
		for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			t.set_stylebox(st, type, StyleBoxEmpty.new())
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			t.set_color(c, type, TEXT)
	t.set_constant("icon_max_width", "CheckButton", 0)

	# --- pannelli ---
	t.set_stylebox("panel", "PanelContainer", panel_style())
	t.set_stylebox("panel", "Panel", panel_style())
	t.set_type_variation("WindowPanel", "PanelContainer")
	t.set_stylebox("panel", "WindowPanel", bevel(PANEL, false, Vector4(3, 3, 3, 3)))
	# barra del titolo blu scuro, testo bianco
	t.set_type_variation("WindowHeader", "PanelContainer")
	var wh := box(TITLE_BAR, 0)
	wh.content_margin_left = 14
	wh.content_margin_right = 6
	wh.content_margin_top = 4
	wh.content_margin_bottom = 4
	t.set_stylebox("panel", "WindowHeader", wh)
	t.set_type_variation("InsetPanel", "PanelContainer")
	t.set_stylebox("panel", "InsetPanel", bevel(INSET, true, Vector4(10, 8, 10, 8), false))
	t.set_type_variation("FieldPanel", "PanelContainer")
	t.set_stylebox("panel", "FieldPanel", bevel(FIELD, true, Vector4(10, 8, 10, 8), false))
	t.set_type_variation("RowPanel", "PanelContainer")
	t.set_stylebox("panel", "RowPanel", bevel(FACE, false, Vector4(10, 6, 10, 6), false))
	t.set_type_variation("TutorialPanel", "PanelContainer")
	var tut = bevel(PANEL, false, Vector4(14, 12, 14, 14))
	tut.outline = HIGHLIGHT
	tut.outline_w = 3
	t.set_stylebox("panel", "TutorialPanel", tut)
	t.set_type_variation("ToastPanel", "PanelContainer")
	var toast := box(Color("#202020"), 0, OUTLINE, 1)
	toast.set_content_margin_all(10)
	t.set_stylebox("panel", "ToastPanel", toast)
	t.set_type_variation("HudBar", "PanelContainer")
	t.set_stylebox("panel", "HudBar", bevel(PANEL, false, Vector4(8, 3, 8, 3)))
	t.set_type_variation("BuildBar", "PanelContainer")
	t.set_stylebox("panel", "BuildBar", bevel(PANEL, false, Vector4(6, 5, 6, 5)))
	# riga delle notizie: schermo scuro incassato
	t.set_type_variation("TickerPanel", "PanelContainer")
	t.set_stylebox("panel", "TickerPanel", bevel(Color("#101810"), true, Vector4(8, 2, 8, 2), false))
	t.set_type_variation("TransparentPanel", "PanelContainer")
	t.set_stylebox("panel", "TransparentPanel", StyleBoxEmpty.new())

	# --- barra di avanzamento: incassata, pieno verde ---
	t.set_stylebox("background", "ProgressBar", bevel(FIELD, true, Vector4(0, 0, 0, 0), false, 1))
	var pb_fill := box(POS_FILL, 0)
	t.set_stylebox("fill", "ProgressBar", pb_fill)
	t.set_color("font_color", "ProgressBar", TEXT)

	# --- cursore del volume (HSlider): binario incassato, parte piena blu, maniglia grigia in rilievo ---
	var track := bevel(FIELD, true, Vector4(0, 4, 0, 4), false, 1)
	t.set_stylebox("slider", "HSlider", track)
	var filled := box(PRIMARY, 0)
	filled.content_margin_top = 4
	filled.content_margin_bottom = 4
	t.set_stylebox("grabber_area", "HSlider", filled)
	t.set_stylebox("grabber_area_highlight", "HSlider", filled)
	var knob := '<svg xmlns="http://www.w3.org/2000/svg" width="14" height="22"><rect width="14" height="22" fill="#1A1A1A"/><rect width="13" height="21" fill="#F4F4F4"/><rect x="1" y="1" width="12" height="20" fill="#7A7A7A"/><rect x="1" y="1" width="11" height="19" fill="#C8C8C8"/></svg>'
	t.set_icon("grabber", "HSlider", svg_texture(knob))
	t.set_icon("grabber_highlight", "HSlider", svg_texture(knob.replace("#C8C8C8", "#D6D6D6")))

	# --- separatori, scroll, tooltip ---
	var sep := StyleBoxLine.new()
	sep.color = BEVEL_DARK
	sep.thickness = 1
	t.set_stylebox("separator", "HSeparator", sep)
	t.set_constant("separation", "HSeparator", 2)
	var vsep := StyleBoxLine.new()
	vsep.color = BEVEL_DARK
	vsep.thickness = 1
	vsep.vertical = true
	t.set_stylebox("separator", "VSeparator", vsep)
	t.set_stylebox("scroll", "VScrollBar", bevel(INSET, true, Vector4(0, 0, 0, 0), false, 1))
	for st in ["grabber", "grabber_highlight", "grabber_pressed"]:
		var g := bevel(FACE if st == "grabber" else SECONDARY_HOVER, false, Vector4(6, 6, 6, 6), true, 1)
		t.set_stylebox(st, "VScrollBar", g)
	var tip := box(TOOLTIP_BG, 0, OUTLINE, 1)
	tip.set_content_margin_all(6)
	t.set_stylebox("panel", "TooltipPanel", tip)
	t.set_color("font_color", "TooltipLabel", TEXT)
	t.set_font("font", "TooltipLabel", font("", 500))
	t.set_font_size("font_size", "TooltipLabel", 15)
	return t


func _label_type(t: Theme, type: String, f: Font, size: int, color: Color) -> void:
	t.set_type_variation(type, "Label")
	t.set_font("font", type, f)
	t.set_font_size("font_size", type, size)
	t.set_color("font_color", type, color)


# ---------------------------------------------------------------- aiuti per costruire l'interfaccia
## Etichetta con stile
## Elenco di regole brevi, una per riga con la sua icona: righe [icona, testo, tono]
## (tono "pos" = verde, "neg" = rosso, "" = normale). Lo usano i suggerimenti e il pannello a destra.
func rules_box(title: String, rows: Array, width := 320) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	if title != "":
		v.add_child(label(title, "StrongLabel"))
	for r in rows:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		var ic := TextureRect.new()
		ic.texture = icon(r[0], 20)
		ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		ic.custom_minimum_size = Vector2(20, 20)
		ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		h.add_child(ic)
		var l := label(r[1], "", true)
		l.custom_minimum_size = Vector2(width - 26, 0)
		var tone: String = r[2] if r.size() > 2 else ""
		if tone == "pos":
			l.add_theme_color_override("font_color", POS_TEXT)
		elif tone == "neg":
			l.add_theme_color_override("font_color", NEG_TEXT)
		h.add_child(l)
		v.add_child(h)
	return v


## Testo semplice delle stesse righe (per tooltip_text, che deve esistere perché il suggerimento compaia)
static func rules_text(title: String, rows: Array) -> String:
	var lines: Array = [title] if title != "" else []
	for r in rows:
		lines.append(r[1])
	return "\n".join(lines)


func label(text: String, type := "", wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	if type != "":
		l.theme_type_variation = type
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## Pulsante con stile, testo, icona facoltativa e misura (altezza 40 / 52 / 64 come la guida).
## Con icona e testo, icona e testo stanno insieme al centro (come nei mockup):
## per cambiare il testo dopo usare set_text().
func button(text: String, type := "", icon_name := "", height := 52, icon_px := 24) -> Button:
	var b := Button.new()
	if type != "":
		b.theme_type_variation = type
	# stile compatto: le altezze della prima guida (40/52/64) diventano 32/40/50
	var size := 16
	if height <= 40:
		size = 15
	elif height >= 64:
		size = 20
	height = roundi(height * 0.78)
	icon_px = maxi(16, roundi(icon_px * 0.8))
	b.custom_minimum_size.y = height
	if size != 16:
		b.add_theme_font_size_override("font_size", size)
	if icon_name == "":
		b.text = text
		return b
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_top = 0
	h.offset_bottom = 0
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 6)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var ic := TextureRect.new()
	ic.texture = icon(icon_name, icon_px)
	ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(ic)
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", b.get_theme_font("font"))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", b.get_theme_color("font_color"))
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(l)
	b.set_meta("label", l)
	b.custom_minimum_size.x = maxf(b.custom_minimum_size.x, 0)
	# larghezza minima: icona + testo + margini
	l.resized.connect(func(): b.custom_minimum_size.x = maxf(b.custom_minimum_size.x, h.get_combined_minimum_size().x + 28))
	return b


## Cambia il testo di un pulsante fatto con button() (con o senza icona)
func set_text(b: Button, text: String) -> void:
	if b.has_meta("label"):
		(b.get_meta("label") as Label).text = text
	else:
		b.text = text


## Riga orizzontale con icona e testo
func icon_row(icon_name: String, text: String, type := "", px := 32, sep := 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	if icon_name != "":
		var tr_ := TextureRect.new()
		tr_.texture = icon(icon_name, px)
		tr_.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		tr_.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(tr_)
	var l := label(text, type)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	return h


## Chip a pillola: "ok" (verde), "off" (neutro), "lock" (grigio), "warn" (giallo)
func chip(text: String, kind := "off", icon_name := "") -> PanelContainer:
	var bg := INSET
	var fg := TEXT2
	match kind:
		"ok":
			bg = POS_BG
			fg = POS_TEXT
		"lock":
			bg = DISABLED
			fg = DISABLED_TEXT
		"warn":
			bg = WARN_BG
			fg = WARN_TEXT
		"neg":
			bg = NEG_BG
			fg = NEG_TEXT
		"kind":
			bg = SELECTED_BG
			fg = PRIMARY_DARK
	var p := PanelContainer.new()
	var s := box(bg, 0, bg.darkened(0.45), 1)
	s.content_margin_left = 8
	s.content_margin_right = 8
	s.content_margin_top = 1
	s.content_margin_bottom = 1
	p.add_theme_stylebox_override("panel", s)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	p.add_child(h)
	if icon_name != "":
		var ic := TextureRect.new()
		ic.texture = icon(icon_name, 16)
		ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(ic)
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font("", 700))
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", fg)
	h.add_child(l)
	p.set_meta("label", l)
	return p


## Campo incassato chiaro dell'intestazione delle finestre (es. "Punti prestigio: 5")
func header_chip(text: String, icon_name := "") -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", bevel(FIELD, true, Vector4(10, 3, 10, 3), false))
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var row := icon_row(icon_name, text, "SubtitleLabel", 20, 6)
	(row.get_child(row.get_child_count() - 1) as Label).add_theme_font_size_override("font_size", 16)
	p.add_child(row)
	p.set_meta("label", row.get_child(row.get_child_count() - 1))
	return p


## Cambia solo il testo di una chip (piccola o d'intestazione)
func set_chip_text(p: PanelContainer, text: String) -> void:
	(p.get_meta("label") as Label).text = text


## Cambia testo e tipo di una chip fatta con chip()
func set_chip(p: PanelContainer, text: String, kind: String) -> void:
	var fresh := chip(text, kind)
	p.add_theme_stylebox_override("panel", fresh.get_theme_stylebox("panel"))
	var l: Label = p.get_meta("label")
	l.text = text
	l.add_theme_color_override("font_color", (fresh.get_meta("label") as Label).get_theme_color("font_color"))
	fresh.free()


## Pallino viola con un numero, in alto a destra di un pulsante icona
func badge(parent: Control, kind := "points") -> PanelContainer:
	var p := PanelContainer.new()
	var s := box(NEG_TEXT if kind == "points" else FACE, 0, OUTLINE, 1)
	s.content_margin_left = 4
	s.content_margin_right = 4
	s.content_margin_top = 0
	s.content_margin_bottom = 0
	p.add_theme_stylebox_override("panel", s)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	p.position = Vector2(parent.custom_minimum_size.x - 14, -6)
	if kind == "points":
		var l := label("", "BadgeLabel")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.custom_minimum_size = Vector2(14, 0)
		p.add_child(l)
		p.set_meta("label", l)
	else:
		var ic := TextureRect.new()
		ic.texture = icon("lock", 16)
		p.add_child(ic)
	parent.add_child(p)
	return p


## Finestra a tutto schermo: sfondo scuro trasparente, riquadro con intestazione
## (icona, titolo, spazio a destra, Chiudi) e corpo. Restituisce {"body", "header_right", "panel"}.
func make_window(host: Control, title: String, icon_name: String, on_close: Callable, margin := Vector2(80, 48)) -> Dictionary:
	var bg := ColorRect.new()
	bg.color = BACKDROP
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(bg)
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.add_theme_constant_override("margin_left", int(margin.x))
	m.add_theme_constant_override("margin_right", int(margin.x))
	m.add_theme_constant_override("margin_top", int(margin.y))
	m.add_theme_constant_override("margin_bottom", int(margin.y))
	host.add_child(m)
	var panel := PanelContainer.new()
	panel.theme_type_variation = "WindowPanel"
	m.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	panel.add_child(v)
	var header := PanelContainer.new()
	header.theme_type_variation = "WindowHeader"
	v.add_child(header)
	var hh := HBoxContainer.new()
	hh.add_theme_constant_override("separation", 12)
	header.add_child(hh)
	var t := icon_row(icon_name, title, "TitleLabel", 28, 10)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tl: Label = t.get_child(t.get_child_count() - 1)
	tl.add_theme_color_override("font_color", WHITE)
	tl.add_theme_font_size_override("font_size", 22)
	hh.add_child(t)
	var right := HBoxContainer.new()
	right.add_theme_constant_override("separation", 10)
	hh.add_child(right)
	var close := Button.new()
	close.icon = icon("close", 18)
	close.custom_minimum_size = Vector2(32, 28)
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close.tooltip_text = tr("Chiudi (Esc)")
	close.add_theme_constant_override("h_separation", 0)
	for st in ["normal", "hover", "pressed", "hover_pressed"]:
		close.add_theme_stylebox_override(st, _button_style(FACE if st != "hover" else SECONDARY_HOVER, OUTLINE, 0, st.contains("pressed"), 2, 4, 2))
	close.pressed.connect(on_close)
	hh.add_child(close)
	var body_m := MarginContainer.new()
	body_m.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_m.add_theme_constant_override("margin_left", 20)
	body_m.add_theme_constant_override("margin_right", 20)
	body_m.add_theme_constant_override("margin_top", 16)
	body_m.add_theme_constant_override("margin_bottom", 16)
	v.add_child(body_m)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	body_m.add_child(body)
	return {"body": body, "header_right": right, "panel": panel}


## Dialogo di conferma (stile della guida): icona di avviso, titolo, testo, No e Sì.
func confirm(host: Node, title: String, text: String, yes_text: String, no_text: String, on_yes: Callable) -> Control:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = BACKDROP
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", panel_style(R_PANEL, PANEL, Vector4(36, 28, 36, 28)))
	p.custom_minimum_size = Vector2(480, 0)
	center.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	p.add_child(v)
	var ic := TextureRect.new()
	ic.texture = icon("warning", 48)
	ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	v.add_child(ic)
	var t := label(title, "SectionLabel")
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var l := label(text, "", true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size = Vector2(400, 0)
	v.add_child(l)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	var no := button(no_text)
	no.custom_minimum_size.x = 150
	no.pressed.connect(root.queue_free)
	row.add_child(no)
	var yes := button(yes_text, "NegativeButton")
	yes.custom_minimum_size.x = 150
	yes.pressed.connect(func():
		root.queue_free()
		on_yes.call())
	row.add_child(yes)
	host.add_child(root)
	return root
