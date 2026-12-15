extends Node
## Autoload "Ui": il tema unico dell'interfaccia (colori, font, forme della guida di stile)
## e qualche aiuto per costruire finestre, chip e icone sempre uguali.
## Il tema si fonde con quello predefinito, quindi vale per menu, HUD, finestre e minigiochi.
## Valori: guida di stile del brief UI e mockup del canvas di design (riferimento 1600x900).

const IconData = preload("res://scripts/ui/icon_data.gd")

# ---------------------------------------------------------------- colori della guida
const BACKDROP := Color(0x1A2434B8)        # #1A2434 al 72%
const PANEL := Color("#FFF8EC")
const INSET := Color("#F6EAD3")
const PANEL_BORDER := Color("#E3D3B8")
const TEXT := Color("#2B3440")
const TEXT2 := Color("#5B6573")
const WHITE := Color("#FFFFFF")
const PRIMARY := Color("#2272B8")
const PRIMARY_DARK := Color("#17548C")
const PRIMARY_HOVER := Color("#2B82CC")
const SECONDARY_BORDER := Color("#D8C8AC")
const SECONDARY_HOVER := Color("#FFFDF7")
const DISABLED := Color("#E4DED4")
const DISABLED_DARK := Color("#CFC7BA")
const DISABLED_TEXT := Color("#6B6458")
const POS_TEXT := Color("#1E7B45")
const POS_FILL := Color("#57C17F")
const POS_BG := Color("#E2F4E6")
const NEG_TEXT := Color("#B83A33")
const NEG_FILL := Color("#F0726A")
const NEG_BG := Color("#FBE3E0")
const NEG_DARK := Color("#8E2A25")
const NEG_HOVER := Color("#C8463F")
const WARN := Color("#F2B233")
const WARN_TEXT := Color("#8A5A00")
const WARN_BG := Color("#FFF1CC")
const HIGHLIGHT := Color("#FFD84D")
const PRESTIGE := Color("#7A5BD6")
const PRESTIGE_DARK := Color("#5B3FB0")
const PRESTIGE_HOVER := Color("#8667E0")
const SELECTED_BG := Color("#DDEBF8")
const SELECTED_HOVER := Color("#F4F9FE")
const CITY_GREEN := Color("#2A7A4B")
const CITY_INDUSTRIAL := Color("#B8561A")
const CITY_TOURIST := Color("#1A7896")
const SHADOW := Color(0.169, 0.204, 0.251, 0.18)   # rgba(43,52,64,.18)

# ---------------------------------------------------------------- misure della guida
const R_CHIP := 8
const R_BUTTON := 14
const R_ICON_BUTTON := 16
const R_PANEL := 20
const R_WINDOW := 28
const R_PILL := 999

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
	"pacchi": "mg_catch", "ruota": "mg_wheel", "traffico": "mg_traffic", "tubi": "mg_pipes",
	"blackout": "mg_blackout", "mercato": "mg_match3", "piano": "mg_plan",
	"lotteria": "mg_lottery", "drone": "mg_drone", "bici": "mg_bike",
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
## Fredoka (titoli e numeri) o Nunito (testo), con il peso voluto (font variabili)
func font(family: String, weight: int) -> Font:
	var key := "%s%d" % [family, weight]
	if _fonts.has(key):
		return _fonts[key]
	var base: Font = load("res://assets/ui/fonts/%s-Variable.ttf" % family)
	var fv := FontVariation.new()
	fv.base_font = base
	fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	_fonts[key] = fv
	return fv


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
## Riquadro piatto: fondo, raggio, bordo e "ombra piena" sotto (spessore in px del bordo inferiore in più)
func box(bg: Color, radius: int, border := Color.TRANSPARENT, border_w := 0, drop := 0, drop_color := Color.TRANSPARENT) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.corner_detail = 8
	s.anti_aliasing = true
	if border_w > 0 or drop > 0:
		s.border_color = border if border_w > 0 else drop_color
		s.set_border_width_all(border_w)
		s.border_width_bottom = border_w + drop
		if drop > 0 and drop_color != border and border_w == 0:
			s.border_color = drop_color
	s.border_blend = false
	return s


## Pulsante nei suoi stati: l'ombra piena di 4 px è il bordo inferiore; premuto = ombra 1 px e 3 px più in basso
func _button_style(bg: Color, dark: Color, radius: int, pressed := false, border_w := 2, pad_h := 22, pad_v := 6) -> StyleBoxFlat:
	var s := box(bg, radius, dark, border_w, 1 if pressed else 4)
	s.content_margin_left = pad_h
	s.content_margin_right = pad_h
	s.content_margin_top = pad_v + (3 if pressed else 0)
	s.content_margin_bottom = pad_v
	if pressed:
		s.expand_margin_top = -3
	return s


func panel_style(radius := R_PANEL, bg := PANEL, pad := Vector4(20, 18, 20, 22)) -> StyleBoxFlat:
	var s := box(bg, radius, PANEL_BORDER, 2)
	s.shadow_color = SHADOW
	s.shadow_size = 14
	s.shadow_offset = Vector2(0, 8)
	s.content_margin_left = pad.x
	s.content_margin_top = pad.y
	s.content_margin_right = pad.z
	s.content_margin_bottom = pad.w
	return s


func _set_button_type(t: Theme, type: String, bg: Color, hover: Color, dark: Color, text: Color, radius := R_BUTTON, pad_h := 22) -> void:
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
	t.default_font = font("Nunito", 600)
	t.default_font_size = 17
	var fredoka := font("Fredoka", 600)

	# --- testi ---
	t.set_color("font_color", "Label", TEXT)
	t.set_constant("line_spacing", "Label", 3)
	_label_type(t, "LogoLabel", font("Fredoka", 700), 104, TEXT)
	_label_type(t, "TitleLabel", fredoka, 40, TEXT)          # titolo finestra 40/48
	_label_type(t, "SectionLabel", fredoka, 26, TEXT)        # titolo sezione 26/32
	_label_type(t, "SubtitleLabel", fredoka, 20, TEXT)       # sottotitolo 20/26
	_label_type(t, "HudNumber", fredoka, 20, TEXT)           # numeri HUD 20/24
	_label_type(t, "BigNumber", fredoka, 48, TEXT)           # numeri grandi 48/56
	_label_type(t, "StrongLabel", font("Nunito", 700), 17, TEXT)
	_label_type(t, "SmallLabel", font("Nunito", 800), 15, TEXT2)   # testo minimo 15
	_label_type(t, "PositiveLabel", font("Nunito", 700), 17, POS_TEXT)
	_label_type(t, "NegativeLabel", font("Nunito", 700), 17, NEG_TEXT)
	_label_type(t, "SmallPositive", font("Nunito", 800), 15, POS_TEXT)
	_label_type(t, "ToastLabel", font("Nunito", 700), 17, WHITE)
	_label_type(t, "BadgeLabel", fredoka, 15, WHITE)

	# --- pulsanti: secondario è quello di base, poi primario, negativo, prestigio ---
	t.set_font("font", "Button", fredoka)
	t.set_font_size("font_size", "Button", 18)
	t.set_constant("h_separation", "Button", 10)
	t.set_constant("icon_max_width", "Button", 32)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_stylebox("normal", "Button", _button_style(WHITE, SECONDARY_BORDER, R_BUTTON))
	t.set_stylebox("hover", "Button", _button_style(SECONDARY_HOVER, SECONDARY_BORDER, R_BUTTON))
	t.set_stylebox("pressed", "Button", _button_style(WHITE, SECONDARY_BORDER, R_BUTTON, true))
	t.set_stylebox("hover_pressed", "Button", _button_style(WHITE, SECONDARY_BORDER, R_BUTTON, true))
	t.set_stylebox("disabled", "Button", _button_style(DISABLED, DISABLED_DARK, R_BUTTON))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		t.set_color(c, "Button", TEXT)
	t.set_color("font_disabled_color", "Button", DISABLED_TEXT)
	t.set_color("icon_disabled_color", "Button", Color(1, 1, 1, 0.55))
	_set_button_type(t, "PrimaryButton", PRIMARY, PRIMARY_HOVER, PRIMARY_DARK, WHITE)
	_set_button_type(t, "NegativeButton", NEG_TEXT, NEG_HOVER, NEG_DARK, WHITE)
	_set_button_type(t, "PrestigeButton", PRESTIGE, PRESTIGE_HOVER, PRESTIGE_DARK, WHITE)
	_set_button_type(t, "UpgradeButton", POS_FILL, Color("#66CA8C"), POS_TEXT, TEXT, R_ICON_BUTTON, 18)

	# pulsante icona in alto a destra (56x56, raggio 16, fondo pannello)
	t.set_type_variation("IconButton", "Button")
	var ib := _button_style(PANEL, PANEL_BORDER, R_ICON_BUTTON, false, 2, 8)
	ib.border_color = PANEL_BORDER
	t.set_stylebox("normal", "IconButton", ib)
	var ibh := _button_style(WHITE, PANEL_BORDER, R_ICON_BUTTON, false, 2, 8)
	t.set_stylebox("hover", "IconButton", ibh)
	t.set_stylebox("pressed", "IconButton", _button_style(PANEL, PANEL_BORDER, R_ICON_BUTTON, true, 2, 8))
	t.set_stylebox("hover_pressed", "IconButton", _button_style(PANEL, PANEL_BORDER, R_ICON_BUTTON, true, 2, 8))
	t.set_stylebox("disabled", "IconButton", _button_style(DISABLED, DISABLED_DARK, R_ICON_BUTTON, false, 2, 8))

	# pulsante della barra di costruzione 92x104: normale, hover (bordo blu), selezionato, disattivato
	t.set_type_variation("BuildButton", "Button")
	t.set_font_size("font_size", "BuildButton", 15)
	t.set_constant("h_separation", "BuildButton", 2)
	t.set_stylebox("normal", "BuildButton", _button_style(WHITE, SECONDARY_BORDER, R_BUTTON, false, 2, 4, 6))
	t.set_stylebox("hover", "BuildButton", _button_style(SELECTED_HOVER, PRIMARY, R_BUTTON, false, 2, 4, 6))
	var sel := _button_style(SELECTED_BG, PRIMARY, R_BUTTON, true, 3, 4, 6)
	t.set_stylebox("pressed", "BuildButton", sel)
	t.set_stylebox("hover_pressed", "BuildButton", sel)
	t.set_stylebox("disabled", "BuildButton", _button_style(DISABLED, DISABLED_DARK, R_BUTTON, false, 2, 4, 6))
	# evidenziato dal tutorial: bordo scuro 3 px e alone giallo
	t.set_type_variation("BuildButtonGlow", "BuildButton")
	var glow := _button_style(WHITE, TEXT, R_BUTTON, false, 3, 4, 6)
	glow.border_width_bottom = 3
	glow.shadow_color = Color(HIGHLIGHT, 0.85)
	glow.shadow_size = 12
	t.set_stylebox("normal", "BuildButtonGlow", glow)
	t.set_stylebox("hover", "BuildButtonGlow", glow)

	# --- menu a tendina (OptionButton) e sua lista ---
	t.set_font("font", "OptionButton", font("Nunito", 800))
	t.set_font_size("font_size", "OptionButton", 17)
	t.set_icon("arrow", "OptionButton", svg_texture('<svg xmlns="http://www.w3.org/2000/svg" width="20" height="20" viewBox="0 0 20 20"><path d="M5 8l5 5 5-5" fill="none" stroke="#2B3440" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"/></svg>'))
	t.set_constant("arrow_margin", "OptionButton", 16)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		t.set_color(c, "OptionButton", TEXT)
	t.set_color("font_disabled_color", "OptionButton", DISABLED_TEXT)
	for st in ["normal", "hover", "pressed", "hover_pressed"]:
		var ob := _button_style(WHITE if st != "hover" else SECONDARY_HOVER, SECONDARY_BORDER, R_BUTTON, false, 2, 16, 10)
		t.set_stylebox(st, "OptionButton", ob)
	var pm := panel_style(R_BUTTON, WHITE, Vector4(6, 6, 6, 6))
	pm.border_color = SECONDARY_BORDER
	t.set_stylebox("panel", "PopupMenu", pm)
	var pm_hover := box(SELECTED_BG, 10)
	pm_hover.set_content_margin_all(8)
	t.set_stylebox("hover", "PopupMenu", pm_hover)
	t.set_font("font", "PopupMenu", font("Nunito", 800))
	t.set_font_size("font_size", "PopupMenu", 17)
	t.set_color("font_color", "PopupMenu", TEXT)
	t.set_color("font_hover_color", "PopupMenu", TEXT)
	t.set_constant("v_separation", "PopupMenu", 12)
	t.set_constant("item_start_padding", "PopupMenu", 12)
	t.set_constant("item_end_padding", "PopupMenu", 12)
	t.set_icon("radio_checked", "PopupMenu", icon("check", 20))
	t.set_icon("radio_unchecked", "PopupMenu", svg_texture('<svg xmlns="http://www.w3.org/2000/svg" width="20" height="20"></svg>'))
	t.set_icon("checked", "PopupMenu", icon("check", 20))

	# --- interruttore (CheckButton) 76x44 ---
	var sw_on := '<svg xmlns="http://www.w3.org/2000/svg" width="76" height="47"><rect width="76" height="44" rx="22" fill="#2272B8"/><circle cx="52" cy="22" r="18" fill="#2B3440" fill-opacity="0.25" transform="translate(0 3)"/><circle cx="52" cy="22" r="18" fill="#FFFFFF"/></svg>'
	var sw_off := '<svg xmlns="http://www.w3.org/2000/svg" width="76" height="47"><rect width="76" height="44" rx="22" fill="#E4DED4"/><circle cx="22" cy="22" r="18" fill="#2B3440" fill-opacity="0.25" transform="translate(0 3)"/><circle cx="22" cy="22" r="18" fill="#FFFFFF"/></svg>'
	t.set_icon("checked", "CheckButton", svg_texture(sw_on))
	t.set_icon("unchecked", "CheckButton", svg_texture(sw_off))
	t.set_icon("checked_disabled", "CheckButton", svg_texture(sw_on))
	t.set_icon("unchecked_disabled", "CheckButton", svg_texture(sw_off))
	t.set_constant("icon_max_width", "CheckButton", 0)
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		t.set_stylebox(st, "CheckButton", StyleBoxEmpty.new())

	# --- pannelli ---
	t.set_stylebox("panel", "PanelContainer", panel_style())
	t.set_stylebox("panel", "Panel", panel_style())
	t.set_type_variation("WindowPanel", "PanelContainer")
	t.set_stylebox("panel", "WindowPanel", panel_style(R_WINDOW, PANEL, Vector4(0, 0, 0, 0)))
	t.set_type_variation("WindowHeader", "PanelContainer")
	var wh := box(INSET, 0)
	wh.corner_radius_top_left = R_WINDOW - 2
	wh.corner_radius_top_right = R_WINDOW - 2
	wh.border_color = PANEL_BORDER
	wh.border_width_bottom = 2
	wh.content_margin_left = 36
	wh.content_margin_right = 36
	wh.content_margin_top = 20
	wh.content_margin_bottom = 20
	t.set_stylebox("panel", "WindowHeader", wh)
	t.set_type_variation("InsetPanel", "PanelContainer")
	var inset := box(INSET, R_PANEL)
	inset.set_content_margin_all(16)
	t.set_stylebox("panel", "InsetPanel", inset)
	t.set_type_variation("RowPanel", "PanelContainer")
	var row := box(WHITE, R_BUTTON, PANEL_BORDER, 2)
	row.content_margin_left = 16
	row.content_margin_right = 16
	row.content_margin_top = 10
	row.content_margin_bottom = 10
	t.set_stylebox("panel", "RowPanel", row)
	t.set_type_variation("TutorialPanel", "PanelContainer")
	var tut := panel_style(R_PANEL, PANEL, Vector4(22, 18, 22, 22))
	tut.border_color = HIGHLIGHT
	tut.set_border_width_all(3)
	t.set_stylebox("panel", "TutorialPanel", tut)
	t.set_type_variation("ToastPanel", "PanelContainer")
	var toast := box(TEXT, 24)   # non a pillola: con testo su più righe diventerebbe un cerchio
	toast.content_margin_left = 22
	toast.content_margin_right = 22
	toast.content_margin_top = 12
	toast.content_margin_bottom = 12
	t.set_stylebox("panel", "ToastPanel", toast)
	t.set_type_variation("HudBar", "PanelContainer")
	t.set_stylebox("panel", "HudBar", panel_style(R_PANEL, PANEL, Vector4(18, 8, 18, 8)))
	t.set_type_variation("BuildBar", "PanelContainer")
	t.set_stylebox("panel", "BuildBar", panel_style(R_PANEL, PANEL, Vector4(10, 10, 10, 12)))
	t.set_type_variation("TransparentPanel", "PanelContainer")
	t.set_stylebox("panel", "TransparentPanel", StyleBoxEmpty.new())

	# --- barra di avanzamento: fondo #F6EAD3 con bordo, pieno verde, a pillola ---
	var pb_bg := box(INSET, R_PILL, PANEL_BORDER, 2)
	pb_bg.border_width_bottom = 2
	t.set_stylebox("background", "ProgressBar", pb_bg)
	var pb_fill := box(POS_FILL, R_PILL)
	t.set_stylebox("fill", "ProgressBar", pb_fill)
	t.set_color("font_color", "ProgressBar", TEXT)

	# --- separatori, scroll, tooltip ---
	var sep := StyleBoxLine.new()
	sep.color = INSET
	sep.thickness = 2
	t.set_stylebox("separator", "HSeparator", sep)
	t.set_constant("separation", "HSeparator", 2)
	var vsep := StyleBoxLine.new()
	vsep.color = PANEL_BORDER
	vsep.thickness = 2
	vsep.vertical = true
	t.set_stylebox("separator", "VSeparator", vsep)
	t.set_stylebox("scroll", "VScrollBar", StyleBoxEmpty.new())
	for st in ["grabber", "grabber_highlight", "grabber_pressed"]:
		var g := box(SECONDARY_BORDER if st == "grabber" else TEXT2, R_PILL)
		g.content_margin_left = 5
		g.content_margin_right = 5
		t.set_stylebox(st, "VScrollBar", g)
	var tip := box(TEXT, R_BUTTON)
	tip.set_content_margin_all(10)
	t.set_stylebox("panel", "TooltipPanel", tip)
	t.set_color("font_color", "TooltipLabel", WHITE)
	t.set_font("font", "TooltipLabel", font("Nunito", 700))
	t.set_font_size("font_size", "TooltipLabel", 15)
	return t


func _label_type(t: Theme, type: String, f: Font, size: int, color: Color) -> void:
	t.set_type_variation(type, "Label")
	t.set_font("font", type, f)
	t.set_font_size("font_size", type, size)
	t.set_color("font_color", type, color)


# ---------------------------------------------------------------- aiuti per costruire l'interfaccia
## Etichetta con stile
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
	b.custom_minimum_size.y = height
	var size := 18
	if height <= 40:
		size = 16
	elif height >= 64:
		size = 22
	if size != 18:
		b.add_theme_font_size_override("font_size", size)
	if icon_name == "":
		b.text = text
		return b
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_top = 0
	h.offset_bottom = -4   # lo spessore dell'ombra sotto
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 10)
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
	l.resized.connect(func(): b.custom_minimum_size.x = maxf(b.custom_minimum_size.x, h.get_combined_minimum_size().x + 44))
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
	var s := box(bg, R_PILL)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 3
	s.content_margin_bottom = 3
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
	l.add_theme_font_override("font", font("Nunito", 800))
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", fg)
	h.add_child(l)
	p.set_meta("label", l)
	return p


## Chip grande bianca dell'intestazione delle finestre (es. "Punti prestigio: 5"), testo Fredoka 18
func header_chip(text: String, icon_name := "") -> PanelContainer:
	var p := PanelContainer.new()
	var s := box(WHITE, R_PILL, PANEL_BORDER, 2)
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	p.add_theme_stylebox_override("panel", s)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var row := icon_row(icon_name, text, "SubtitleLabel", 24, 8)
	(row.get_child(row.get_child_count() - 1) as Label).add_theme_font_size_override("font_size", 18)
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
	var s := box(PRESTIGE if kind == "points" else WHITE, R_PILL, WHITE if kind == "points" else DISABLED_DARK, 2)
	s.content_margin_left = 6
	s.content_margin_right = 6
	s.content_margin_top = 1
	s.content_margin_bottom = 1
	p.add_theme_stylebox_override("panel", s)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	p.position = Vector2(parent.custom_minimum_size.x - 18, -8)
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
	hh.add_theme_constant_override("separation", 16)
	header.add_child(hh)
	var t := icon_row(icon_name, title, "TitleLabel", 40, 16)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hh.add_child(t)
	var right := HBoxContainer.new()
	right.add_theme_constant_override("separation", 16)
	hh.add_child(right)
	var close := Button.new()
	close.icon = icon("close", 28)
	close.custom_minimum_size = Vector2(52, 52)
	close.tooltip_text = tr("Chiudi (Esc)")
	close.add_theme_constant_override("h_separation", 0)
	var cs := _button_style(WHITE, SECONDARY_BORDER, R_BUTTON, false, 2, 10)
	close.add_theme_stylebox_override("normal", cs)
	close.pressed.connect(on_close)
	hh.add_child(close)
	var body_m := MarginContainer.new()
	body_m.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_m.add_theme_constant_override("margin_left", 36)
	body_m.add_theme_constant_override("margin_right", 36)
	body_m.add_theme_constant_override("margin_top", 24)
	body_m.add_theme_constant_override("margin_bottom", 28)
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
