extends CanvasLayer
## Interfaccia 2D sopra la città: risorse, pulsanti di costruzione,
## pannello dell'edificio selezionato, minigioco, pannello di debug.

const B = preload("res://scripts/balance.gd")
const CityView = preload("res://scripts/city_view.gd")
const EventBalloon = preload("res://scripts/event_balloon.gd")
const Economy = preload("res://scripts/economy.gd")
const PrestigePanel = preload("res://scripts/prestige_panel.gd")
const Objectives = preload("res://scripts/objectives.gd")
const Tutorial = preload("res://scripts/tutorial.gd")
const SpecPanel = preload("res://scripts/spec_panel.gd")
const OptionsPanel = preload("res://scripts/ui/options_panel.gd")
const TipButton = preload("res://scripts/ui/tip_button.gd")
const TipBox = preload("res://scripts/ui/tip_box.gd")

var city: CityView

# barra delle risorse
var _res := {}             # chiave -> Label (valore) ; chiave_rate -> Label (al secondo)
var _region_label: Label
# barra di costruzione
const Thumbs = preload("res://scripts/ui/thumbs.gd")
var _thumbs: Node   # miniature 3D degli edifici
var _build_buttons := {}   # tipo -> Button (con meta "icon", "name", "cost", "lock")
var _bulldoze_btn: Button
var _overlay_btn: Button
# pannello a destra
var _info_icon: TextureRect
var _info_title: Label
var _info_text: Label
var _info_rules: VBoxContainer   # regole brevi con icone (Ui.rules_box)
var _info_sections: VBoxContainer
var _info_panel: PanelContainer
var _upgrade_btn: Button
var _upgrade_cost: Label
var _upgrade_title: Label
var _branch_box: VBoxContainer
var _branch_rows: Array = []   # per ogni ramo: {"name", "grade", "effect", "btn"}
var _move_btn: Button
var _remove_btn: Button
var _district_btn: Button
var _actions_row: HBoxContainer
var _vis := {}   # pulsanti del pannello a destra che devono essere visibili
# in alto a destra
var _prestige_btn: Button
var _prestige_badge: PanelContainer
var _prestige_ready_btn: Button
var _menu_drop: PanelContainer   # tendina del pulsante Menu
var _spec_btn: Button
var _spec_badge: PanelContainer
var _spec_lock: PanelContainer
# obiettivi
var _obj_labels: Array = []
var _obj_bars: Array = []
var _ach_btn: Button
var _tutorial: Tutorial
var _debug_box: PanelContainer
var _debug_label: Label
# riga delle notizie in basso
var _ticker_clip: Control
var _ticker_label: Label
var _ticker_hist: Array = []   # ultime notizie, ripassano a rotazione
var _ticker_idx := 0
var _ticker_hold := 0.0        # secondi in cui la notizia nuova resta ferma a sinistra
const TICKER_SPEED := 70.0     # pixel al secondo
const TICKER_H := 24
const TOP_H := 40              # altezza della barra in alto
var _date_label: Label
var _ach_overlay: Control
var _refresh_timer := 0.0


## Disposizione (riferimento 1600x900), stile "programma anni '90": una barra unica in alto
## (regione, data, risorse, pulsanti), obiettivi a sinistra, tutorial al centro, pannello
## dell'edificio a destra solo quando serve, barra di costruzione bassa e riga delle notizie in fondo.
func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# fumetto degli eventi minigioco sopra la città (sotto tutti i pannelli)
	var balloon := EventBalloon.new()
	balloon.city = city
	balloon.play.connect(_start_minigame)
	root.add_child(balloon)

	_build_resource_bar(root)
	_build_top_right(root)
	_build_objectives(root)
	_build_info_panel(root)
	_thumbs = Thumbs.new()
	add_child(_thumbs)
	_build_build_bar(root)
	_build_debug(root)

	# --- tutorial ---
	_tutorial = Tutorial.new()
	_tutorial.city = city
	root.add_child(_tutorial)

	_build_ticker(root)

	Game.notify.connect(_show_notice)
	Game.city_changed.connect(_refresh)
	city.cell_clicked.connect(func(_c): _refresh())
	city.hover_changed.connect(_refresh_info)
	city.overlay_changed.connect(func(): _show_notice(_overlay_legend()))
	if Game.pending_message != "":
		# dopo il primo fotogramma: prima di allora il testo non ha ancora una larghezza
		# e il riquadro diventava altissimo (un grande semicerchio scuro in basso)
		_show_notice.call_deferred(Game.pending_message)
		Game.pending_message = ""
	else:
		_show_notice(tr("Benvenuto, sindaco! Qui in basso scorrono le notizie della città."))
	_refresh()


# ---------------------------------------------------------------- costruzione dell'interfaccia
func _build_resource_bar(root: Control) -> void:
	var bar := PanelContainer.new()
	bar.theme_type_variation = "HudBar"
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.offset_bottom = TOP_H
	root.add_child(bar)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	bar.add_child(h)
	var region := Ui.icon_row(Ui.REGION_ICON.get(Game.region, "plains"), "", "", 22, 6)
	_region_label = region.get_child(1)
	_region_label.add_theme_font_override("font", Ui.font("", 700))
	_region_label.add_theme_font_size_override("font_size", 16)
	h.add_child(region)
	# data in gioco (giorno, mese, anno e ora): avanza col ciclo giorno/notte
	var dsep := VSeparator.new()
	dsep.custom_minimum_size = Vector2(2, 26)
	h.add_child(dsep)
	var date := Ui.icon_row("clock", "", "HudNumber", 20, 6)
	date.tooltip_text = tr("Data in città")
	date.mouse_filter = Control.MOUSE_FILTER_PASS
	_date_label = date.get_child(1)
	_date_label.custom_minimum_size = Vector2(150, 0)
	h.add_child(date)
	for item in [["coins", "coins", tr("Monete")], ["materials", "materials", tr("Materiali")],
			["citizens", "residents", tr("Abitanti")], ["energy", "energy", tr("Energia")],
			["happiness", "happiness", tr("Felicità")]]:
		var sep := VSeparator.new()
		sep.custom_minimum_size = Vector2(2, 26)
		h.add_child(sep)
		var row := TipBox.new()
		row.add_theme_constant_override("separation", 5)
		row.tooltip_text = item[2]
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		h.add_child(row)
		_res[item[0] + "_row"] = row
		var ic := TextureRect.new()
		ic.texture = Ui.icon(item[1], 22)
		ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(ic)
		var val := Ui.label("", "HudNumber")
		val.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(val)
		_res[item[0]] = val
		if item[0] in ["coins", "materials", "citizens"]:
			var sub := Ui.label("", "SmallPositive" if item[0] != "citizens" else "SmallLabel")
			sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(sub)
			_res[item[0] + "_rate"] = sub


func _icon_button(root: Control, icon_name: String, x_from_right: float) -> Button:
	var b := Button.new()
	b.theme_type_variation = "IconButton"
	b.icon = Ui.icon(icon_name, 24)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size = Vector2(40, 32)
	b.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	b.offset_left = -x_from_right - 40
	b.offset_right = -x_from_right
	b.offset_top = 4
	b.offset_bottom = 36
	root.add_child(b)
	return b


func _build_top_right(root: Control) -> void:
	var menu_btn := _icon_button(root, "menu", 6 + 44 * 2)
	menu_btn.tooltip_text = tr("Menu")
	# il pulsante Menu apre una tendina sotto di sé: Opzioni oppure torna al menu principale
	var drop := PanelContainer.new()
	drop.theme_type_variation = "WindowPanel"
	drop.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	drop.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	drop.offset_right = -6 - 44 * 2 + 40
	drop.offset_top = 40
	drop.visible = false
	root.add_child(drop)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 4)
	drop.add_child(dv)
	var opt_b := Ui.button(tr("Opzioni"), "", "settings", 40)
	opt_b.pressed.connect(func():
		drop.visible = false
		_open_options())
	dv.add_child(opt_b)
	var main_b := Ui.button(tr("Torna al menu principale"), "", "menu", 40)
	main_b.pressed.connect(func():
		Game.save_game()
		get_tree().change_scene_to_file("res://scenes/menu.tscn"))
	dv.add_child(main_b)
	menu_btn.pressed.connect(func(): drop.visible = not drop.visible)
	_menu_drop = drop
	_prestige_btn = _icon_button(root, "prestige", 6 + 44)
	_prestige_btn.pressed.connect(_open_prestige)
	_prestige_badge = Ui.badge(_prestige_btn)
	# stato speciale "Nuova città pronta!": pulsante viola largo, con alone giallo
	_prestige_ready_btn = Ui.button("", "PrestigeButton", "prestige", 40, 24)
	_prestige_ready_btn.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_prestige_ready_btn.add_theme_font_size_override("font_size", 13)
	var glow = _prestige_ready_btn.get_theme_stylebox("normal").duplicate()
	glow.outline = Ui.HIGHLIGHT
	glow.outline_w = 3
	_prestige_ready_btn.add_theme_stylebox_override("normal", glow)
	_prestige_ready_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_prestige_ready_btn.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_prestige_ready_btn.offset_right = -6 - 44
	_prestige_ready_btn.offset_left = -6 - 44 - 220
	_prestige_ready_btn.offset_top = 4
	_prestige_ready_btn.offset_bottom = 36
	_prestige_ready_btn.pressed.connect(_open_prestige)
	root.add_child(_prestige_ready_btn)
	_spec_btn = _icon_button(root, "specpoints", 6)
	_spec_btn.pressed.connect(func():
		city.set_mode(CityView.Mode.SELECT)
		add_child(SpecPanel.new()))
	_spec_badge = Ui.badge(_spec_btn)
	_spec_lock = Ui.badge(_spec_btn, "lock")


func _open_options() -> void:
	city.set_mode(CityView.Mode.SELECT)
	add_child(OptionsPanel.new())


func _build_objectives(root: Control) -> void:
	var ob := PanelContainer.new()
	ob.position = Vector2(8, TOP_H + 8)
	ob.custom_minimum_size = Vector2(300, 0)
	root.add_child(ob)
	var head := Ui.icon_row("objectives", tr("Obiettivi"), "SubtitleLabel", 20, 6)
	var title_l: Label = head.get_child(head.get_child_count() - 1)
	title_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	var ov := _titled(ob, head, title_l, body)
	head.add_child(_collapse_button(ov.get_parent(), "objectives_closed"))
	ov = body
	for i in B.OBJECTIVES_ACTIVE:
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 3)
		ov.add_child(box)
		var l := Ui.label("", "", true)
		l.custom_minimum_size = Vector2(276, 0)
		box.add_child(l)
		var bar := ProgressBar.new()
		bar.max_value = 1.0
		bar.custom_minimum_size = Vector2(276, 10)
		bar.show_percentage = false
		box.add_child(bar)
		_obj_labels.append(l)
		_obj_bars.append(bar)
	_ach_btn = Ui.button("", "", "achievements", 40, 22)
	_ach_btn.pressed.connect(_open_achievements)
	ov.add_child(_ach_btn)


func _build_info_panel(root: Control) -> void:
	var info := PanelContainer.new()
	info.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	info.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	info.grow_vertical = Control.GROW_DIRECTION_END
	info.offset_top = TOP_H + 8
	info.offset_right = -8
	info.custom_minimum_size = Vector2(320, 0)
	root.add_child(info)
	_info_panel = info
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 8)
	# tutto il resto sta in "iv", che si chiude con la freccia del titolo
	var iv := VBoxContainer.new()
	iv.add_theme_constant_override("separation", 10)
	_info_icon = TextureRect.new()
	_info_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_info_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_info_icon.custom_minimum_size = Vector2(32, 32)
	_info_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_row.add_child(_info_icon)
	_info_title = Ui.label("", "SubtitleLabel", true)
	_info_title.custom_minimum_size = Vector2(230, 0)
	_info_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(_info_title)
	_titled(info, title_row, _info_title, iv)
	var col_btn := _collapse_button(iv.get_parent(), "info_closed")
	col_btn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	title_row.add_child(col_btn)
	# i pulsanti stanno sopra il testo, così non si spostano quando il testo cambia lunghezza
	# pulsante Potenzia grande (72 px): icona, nome e costo su due righe, tasto U a destra (come nel mockup)
	_upgrade_btn = Button.new()
	_upgrade_btn.theme_type_variation = "UpgradeButton"
	_upgrade_btn.custom_minimum_size = Vector2(0, 72)
	_upgrade_btn.pressed.connect(func(): Game.upgrade(city.selected))
	iv.add_child(_upgrade_btn)
	var uh := HBoxContainer.new()
	uh.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	uh.offset_left = 18
	uh.offset_right = -18
	uh.offset_bottom = -4
	uh.add_theme_constant_override("separation", 12)
	uh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_upgrade_btn.add_child(uh)
	var uic := TextureRect.new()
	uic.texture = Ui.icon("upgrade", 32)
	uic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	uic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	uic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	uh.add_child(uic)
	var uv := VBoxContainer.new()
	uv.add_theme_constant_override("separation", 0)
	uv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	uv.alignment = BoxContainer.ALIGNMENT_CENTER
	uv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	uh.add_child(uv)
	_upgrade_title = Ui.label("", "SubtitleLabel")
	_upgrade_title.add_theme_font_size_override("font_size", 22)
	uv.add_child(_upgrade_title)
	_upgrade_cost = Ui.label("", "StrongLabel")
	_upgrade_cost.add_theme_font_override("font", Ui.font("Nunito", 800))
	uv.add_child(_upgrade_cost)
	var key := PanelContainer.new()
	var ks := Ui.box(Ui.WHITE, 8, Ui.POS_TEXT, 2)
	ks.content_margin_left = 8
	ks.content_margin_right = 8
	ks.content_margin_top = 2
	ks.content_margin_bottom = 2
	key.add_theme_stylebox_override("panel", ks)
	key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var kl := Ui.label("U", "SubtitleLabel")
	kl.add_theme_font_size_override("font_size", 16)
	key.add_child(kl)
	uh.add_child(key)
	# rami di potenziamento (valgono per tutti gli edifici dello stesso tipo)
	_branch_box = VBoxContainer.new()
	_branch_box.add_theme_constant_override("separation", 8)
	iv.add_child(_branch_box)
	var bh := Ui.label(tr("Valgono per tutti gli edifici di questo tipo · ogni grado: +%d%% lavoratori ed energia") % roundi(B.BRANCH_UPKEEP * 100), "SmallLabel", true)
	bh.custom_minimum_size = Vector2(296, 0)
	_branch_box.add_child(bh)
	for i in 3:
		var row := PanelContainer.new()
		row.theme_type_variation = "RowPanel"
		_branch_box.add_child(row)
		# una riga compatta: a sinistra nome, gradi ed effetto; a destra il pulsante con il costo
		var rh := HBoxContainer.new()
		rh.add_theme_constant_override("separation", 8)
		row.add_child(rh)
		var rv := VBoxContainer.new()
		rv.add_theme_constant_override("separation", 0)
		rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rh.add_child(rv)
		var top := HBoxContainer.new()
		rv.add_child(top)
		var nl := Ui.label("", "StrongLabel")
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(nl)
		var gl := Ui.label("", "SmallLabel")
		top.add_child(gl)
		var el := Ui.label("", "SmallLabel", true)
		el.custom_minimum_size = Vector2(170, 0)
		rv.add_child(el)
		var bb := Ui.button("", "UpgradeButton", "", 40, 20)
		bb.custom_minimum_size.x = 110
		bb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bb.pressed.connect(func(): Game.buy_branch(Game.eco.type_at(city.selected), i))
		rh.add_child(bb)
		_branch_rows.append({"name": nl, "grade": gl, "effect": el, "btn": bb})
	_actions_row = HBoxContainer.new()
	_actions_row.add_theme_constant_override("separation", 10)
	iv.add_child(_actions_row)
	_move_btn = Ui.button(tr("Sposta (gratis)"), "", "move", 40, 20)
	_move_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_move_btn.pressed.connect(func(): city.set_mode(CityView.Mode.MOVE))
	_actions_row.add_child(_move_btn)
	_remove_btn = Ui.button(tr("Togli (rimborso completo)"), "", "bulldozer", 40, 20)
	_remove_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_remove_btn.pressed.connect(func(): Game.remove_at(city.selected))
	_actions_row.add_child(_remove_btn)
	_district_btn = Ui.button("", "PrimaryButton", "", 40)
	_district_btn.pressed.connect(func(): Game.buy_district(Game.eco.district_of(city.selected)))
	iv.add_child(_district_btn)
	iv.add_child(HSeparator.new())
	_info_text = Ui.label("", "", true)
	_info_text.custom_minimum_size = Vector2(296, 0)
	iv.add_child(_info_text)
	_info_rules = VBoxContainer.new()
	iv.add_child(_info_rules)
	_info_sections = VBoxContainer.new()
	_info_sections.add_theme_constant_override("separation", 10)
	iv.add_child(_info_sections)


## Pannello con barra del titolo blu (come le finestre): "head" nella barra, "body" sotto
## con un margine. Restituisce il corpo (body) e mette il titolo in bianco.
func _titled(panel: PanelContainer, head: Control, title: Label, body: Control) -> Control:
	panel.theme_type_variation = "WindowPanel"
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	panel.add_child(v)
	var bar := PanelContainer.new()
	bar.theme_type_variation = "WindowHeader"
	bar.add_child(head)
	v.add_child(bar)
	title.add_theme_color_override("font_color", Ui.WHITE)
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 10)
	m.add_child(body)
	v.add_child(m)
	return body


## Freccia per chiudere/aprire un pannello: nasconde "body" e ricorda la scelta
func _collapse_button(body: Control, key: String) -> Button:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(24, 24)
	b.tooltip_text = tr("Chiudi o apri il pannello")
	var closed: bool = Settings.get_ui(key, false)
	body.visible = not closed
	b.icon = _chevron(closed)
	b.pressed.connect(func():
		body.visible = not body.visible
		b.icon = _chevron(not body.visible)
		Settings.set_ui(key, not body.visible))
	return b


static var _chevrons := {}


static func _chevron(closed: bool) -> Texture2D:
	if not _chevrons.has(closed):
		# freccia giù = aperto, freccia a destra = chiuso (stesso disegno della tendina del tema)
		# triangolino bianco sulla barra blu del titolo
		var path := "M7 4l7 6-7 6z" if closed else "M4 7h12l-6 7z"
		_chevrons[closed] = Ui.svg_texture('<svg xmlns="http://www.w3.org/2000/svg" width="20" height="20" viewBox="0 0 20 20"><path d="%s" fill="#FFFFFF"/></svg>' % path)
	return _chevrons[closed]


## Pulsante della barra di costruzione (basso e compatto): miniatura o icona, nome su una riga, costo su una riga
func _make_build_button(icon_name: String, toggle := true, type := "") -> Button:
	var b := TipButton.new()
	b.theme_type_variation = "BuildButton"
	# gli edifici sono più larghi (miniatura 3D, nome su due righe, due costi);
	# gli strumenti (seleziona, ruspa, vista, minigiochi) più stretti
	var w := 96 if type != "" else 68
	b.custom_minimum_size = Vector2(w, 80)
	b.clip_contents = true
	b.toggle_mode = toggle
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_top = 4
	v.offset_bottom = -4
	v.offset_left = 3
	v.offset_right = -3
	v.add_theme_constant_override("separation", 0)
	v.alignment = BoxContainer.ALIGNMENT_BEGIN if type != "" else BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var ic := TextureRect.new()
	var thumb: Texture2D = _thumbs.get_texture(type) if type != "" else null
	if thumb != null:
		ic.texture = thumb
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.custom_minimum_size = Vector2(0, 38)
	else:
		ic.texture = Ui.icon(icon_name, 26)
		ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		ic.custom_minimum_size = Vector2(0, 30)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(ic)
	var name_l := Ui.label("", "")
	name_l.add_theme_font_override("font", Ui.font("", 700))
	name_l.add_theme_font_size_override("font_size", 13)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_l.custom_minimum_size = Vector2(w - 6, 0)
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(name_l)
	# costi sulla stessa riga: monete e (se servono) materiali
	var cost := HBoxContainer.new()
	cost.alignment = BoxContainer.ALIGNMENT_CENTER
	cost.add_theme_constant_override("separation", 5)
	cost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(cost)
	var lock := TextureRect.new()
	lock.texture = Ui.icon("lock", 14)
	lock.position = Vector2(w - 18, 4)
	lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lock.visible = false
	b.add_child(lock)
	b.set_meta("icon", ic)
	b.set_meta("name", name_l)
	b.set_meta("cost", cost)
	b.set_meta("lock", lock)
	return b


## Riempie la riga del costo: icona moneta + numero, icona materiali + numero (o un testo)
## Miniatura 3D dell'edificio, o la sua icona se il modello manca
func _building_tex(type: String) -> Texture2D:
	var t: Texture2D = _thumbs.get_texture(type)
	return t if t != null else Ui.icon(Ui.BUILDING_ICON.get(type, "house"), 32)


func _set_cost(b: Button, coins: float, mats: float, text := "") -> void:
	var cost: BoxContainer = b.get_meta("cost")
	var key := "%s|%s|%s|%s" % [coins, mats, text, b.disabled]
	if cost.get_meta("key", "") == key:
		return
	cost.set_meta("key", key)
	for c in cost.get_children():
		c.queue_free()
	var col := Ui.DISABLED_TEXT if b.disabled else Ui.TEXT
	var w := b.custom_minimum_size.x - 6
	if text != "":
		var l := Ui.label(text, "")
		l.add_theme_font_override("font", Ui.font("", 600))
		l.add_theme_font_size_override("font_size", 13)
		l.add_theme_color_override("font_color", col)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.custom_minimum_size = Vector2(w, 0)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cost.add_child(l)
		return
	for part in [["coins", coins], ["materials", mats]]:
		if part[1] <= 0.0 and part[0] == "materials":
			continue
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 2)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ic := TextureRect.new()
		ic.texture = Ui.icon(part[0], 14)
		ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(ic)
		var l := Ui.label(Game.fmt(part[1]), "")
		l.add_theme_font_override("font", Ui.font("", 600))
		l.add_theme_font_size_override("font_size", 13)
		l.add_theme_color_override("font_color", col)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(l)
		cost.add_child(row)


func _build_build_bar(root: Control) -> void:
	var bottom := PanelContainer.new()
	bottom.theme_type_variation = "BuildBar"
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_bottom = -TICKER_H
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(bottom)
	# va a capo da solo quando i pulsanti non stanno in una riga (con tutto sbloccato sono tanti)
	var hb := HFlowContainer.new()
	hb.alignment = FlowContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("h_separation", 3)
	hb.add_theme_constant_override("v_separation", 3)
	bottom.add_child(hb)
	var sel_btn := _make_build_button("select", false)
	(sel_btn.get_meta("name") as Label).text = tr("Seleziona")
	sel_btn.tooltip_text = tr("Seleziona\n(Esc)")
	sel_btn.pressed.connect(func(): city.set_mode(CityView.Mode.SELECT))
	hb.add_child(sel_btn)
	for type in B.BUILD_ORDER:
		var b := _make_build_button(Ui.BUILDING_ICON.get(type, "house"), true, type)
		b.pressed.connect(_on_build_pressed.bind(type))
		hb.add_child(b)
		_build_buttons[type] = b
	_bulldoze_btn = _make_build_button("bulldozer")
	(_bulldoze_btn.get_meta("name") as Label).text = tr("Ruspa")
	_bulldoze_btn.tooltip_text = tr("Ruspa\n(togli strade ed edifici)")
	_bulldoze_btn.pressed.connect(func(): city.set_mode(CityView.Mode.BULLDOZE))
	hb.add_child(_bulldoze_btn)
	_overlay_btn = _make_build_button("view", false)
	(_overlay_btn.get_meta("name") as Label).text = tr("Vista (V)")
	_overlay_btn.tooltip_text = tr("Vista a colori (V)\nfelicità · energia · collegamenti")
	_overlay_btn.pressed.connect(func(): city.cycle_overlay())
	hb.add_child(_overlay_btn)


func _build_debug(root: Control) -> void:
	# --- pannello debug a sinistra (F1 per mostrarlo) ---
	_debug_box = PanelContainer.new()
	_debug_box.position = Vector2(16, 420)
	_debug_box.visible = false   # F1 per mostrarlo
	root.add_child(_debug_box)
	var dv := VBoxContainer.new()
	_debug_box.add_child(dv)
	var dt := Ui.label(tr("DEBUG (F1 mostra/nasconde)"), "SmallLabel")
	dv.add_child(dt)
	var speed_row := HBoxContainer.new()
	dv.add_child(speed_row)
	for s in [1.0, 10.0, 100.0]:
		var sb := Ui.button("x%d" % int(s), "", "", 40)
		sb.pressed.connect(_set_speed.bind(s))
		speed_row.add_child(sb)
	var row2 := HBoxContainer.new()
	dv.add_child(row2)
	var add_c := Ui.button(tr("+1000 monete"), "", "", 40)
	add_c.pressed.connect(func(): Game.eco.add_coins(1000.0))
	row2.add_child(add_c)
	var add_m := Ui.button(tr("+100 materiali"), "", "", 40)
	add_m.pressed.connect(_on_add_materials)
	row2.add_child(add_m)
	for pair in [[tr("Rifai il tutorial"), func(): _tutorial.restart()],
			[tr("Sblocca minigiochi + evento subito"), _on_debug_minigames],
			[tr("x100 tutto (prova prestige)"), _on_debug_rich],
			[tr("Azzera partita"), _on_reset_pressed]]:
		var b := Ui.button(pair[0], "", "", 40)
		b.pressed.connect(pair[1])
		dv.add_child(b)
	_debug_label = Ui.label("", "SmallLabel")
	dv.add_child(_debug_label)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not (event as InputEventKey).echo:
		var key := (event as InputEventKey).physical_keycode
		if key == KEY_ESCAPE and _menu_drop.visible:
			get_viewport().set_input_as_handled()
			_menu_drop.visible = false
		elif key == KEY_ESCAPE and is_instance_valid(_ach_overlay):
			get_viewport().set_input_as_handled()
			_ach_overlay.queue_free()
		elif key == KEY_F1:
			_debug_box.visible = not _debug_box.visible
		elif key == KEY_U and city.mode == CityView.Mode.SELECT and Game.eco.type_at(city.selected) == "strada":
			# U = trasforma in viale la strada selezionata (più comodo del pulsante)
			Game.upgrade(city.selected)


func _process(delta: float) -> void:
	_process_ticker(delta)
	_refresh_timer -= delta
	if _refresh_timer <= 0.0:
		_refresh_timer = 0.1
		_refresh()


# ---------------------------------------------------------------- riga delle notizie
func _build_ticker(root: Control) -> void:
	var p := PanelContainer.new()
	p.theme_type_variation = "TickerPanel"
	p.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	p.offset_top = -TICKER_H
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(p)
	_ticker_clip = Control.new()
	_ticker_clip.clip_contents = true
	_ticker_clip.custom_minimum_size = Vector2(0, TICKER_H - 4)
	_ticker_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(_ticker_clip)
	_ticker_label = Ui.label("", "TickerLabel")
	_ticker_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ticker_clip.add_child(_ticker_label)


## Una notizia nuova compare subito a sinistra, gialla, ferma per qualche secondo;
## poi scorre via e le ultime notizie ripassano a rotazione.
func _show_notice(text: String) -> void:
	text = text.replace("\n", "  ·  ")
	_ticker_hist.append(text)
	if _ticker_hist.size() > 8:
		_ticker_hist.pop_front()
	_ticker_idx = _ticker_hist.size() - 1
	_set_ticker_text(text)
	_ticker_label.position.x = 4.0
	_ticker_label.add_theme_color_override("font_color", Ui.HIGHLIGHT)
	_ticker_hold = 5.0


func _set_ticker_text(text: String) -> void:
	_ticker_label.text = "» " + text
	_ticker_label.size = Vector2.ZERO
	_ticker_label.position.y = maxf(0.0, (_ticker_clip.size.y - _ticker_label.size.y) / 2.0)


func _process_ticker(delta: float) -> void:
	if _ticker_hold > 0.0:
		_ticker_hold -= delta
		if _ticker_hold < 2.0:
			_ticker_label.remove_theme_color_override("font_color")
		return
	_ticker_label.position.x -= TICKER_SPEED * delta
	if _ticker_label.position.x + _ticker_label.size.x < 0.0 and not _ticker_hist.is_empty():
		_ticker_idx = (_ticker_idx + 1) % _ticker_hist.size()
		_set_ticker_text(_ticker_hist[_ticker_idx])
		_ticker_label.position.x = _ticker_clip.size.x


func _set_speed(s: float) -> void:
	Game.speed = s


func _on_debug_minigames() -> void:
	for id in B.MINIGAME_ORDER:
		if not Game.minigames_unlocked.has(id):
			Game.minigames_unlocked.append(id)
	Game.debug_event_now()


func _on_debug_rich() -> void:
	# moltiplica per 100 monete e materiali (minimo 1M monete e 50K materiali)
	var e: Economy = Game.eco
	e.add_coins(maxf(e.coins * 99.0, 1000000.0))
	e.materials += maxf(e.materials * 99.0, 50000.0)


func _on_add_materials() -> void:
	Game.eco.materials += 100.0


func _on_reset_pressed() -> void:
	Game.reset_game()
	city.selected = Vector2i(-1, -1)
	city.set_mode(CityView.Mode.SELECT)


func _open_achievements() -> void:
	var overlay := Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(overlay)
	var w: Dictionary = Ui.make_window(overlay, tr("Traguardi"), "achievements", overlay.queue_free)
	(w["header_right"] as HBoxContainer).add_child(Ui.header_chip(tr("Traguardi %d/%d") % [Game.obj.achievements.size(), Objectives.ACHIEVEMENTS.size()], "achievements"))
	var body: VBoxContainer = w["body"]
	body.add_child(Ui.label(tr("Traguardi permanenti: ognuno dà +%d%% a tutta la produzione, anche dopo il prestige") % roundi(B.ACHIEVEMENT_BONUS * 100), "", true))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 10)
	body.add_child(grid)
	for id in Objectives.ACHIEVEMENTS:
		var got: bool = Game.obj.achievements.has(id)
		var row := PanelContainer.new()
		row.theme_type_variation = "RowPanel"
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(row)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		row.add_child(h)
		var ic := TextureRect.new()
		ic.texture = Ui.icon("check" if got else "lock", 32)
		ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(ic)
		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", 0)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(tv)
		tv.add_child(Ui.label(tr(Objectives.ACHIEVEMENTS[id][0]), "SubtitleLabel"))
		var d := Ui.label(tr(Objectives.ACHIEVEMENTS[id][1]), "SmallLabel", true)
		tv.add_child(d)
		h.add_child(Ui.chip(tr("Completato") if got else tr("Da completare"), "ok" if got else "off", "check" if got else ""))
	_ach_overlay = overlay


func _open_prestige() -> void:
	city.set_mode(CityView.Mode.SELECT)
	add_child(PrestigePanel.new())


func _on_build_pressed(type: String) -> void:
	city.set_mode(CityView.Mode.BUILD, type)


## Clic sul fumetto in città (Game.start_event ha già tolto l'evento)
func _start_minigame(id: String) -> void:
	city.set_mode(CityView.Mode.SELECT)
	var mg: Control = load(B.MINIGAMES[id]["script"]).new()
	mg.set("game_id", id)
	add_child(mg)


## Costo breve per i pulsanti stretti: "1.2K" oppure "1.2K + 50 mat."
func _short_cost(c: Vector2) -> String:
	return Game.fmt(c.x) if c.y <= 0.0 else "%s + %s" % [Game.fmt(c.x), Game.fmt(c.y)]


func _cost_text(c: Vector2) -> String:
	var t := tr("%s monete") % Game.fmt(c.x)
	if c.y > 0.0:
		t += tr(" + %s mat.") % Game.fmt(c.y)
	return t


func _refresh() -> void:
	if city == null:
		return
	var e: Economy = Game.eco
	# --- in alto a destra: prestigio e specializzazioni ---
	var ready := Game.prestige_available()
	_prestige_btn.visible = not ready
	_prestige_ready_btn.visible = ready
	if ready:
		_prestige_ready_btn.text = tr("Nuova città pronta!\n+%d punti prestigio") % Game.prestige_gain()
	_prestige_btn.tooltip_text = tr("Prestigio\n%d punti") % Game.prestige_points
	_set_badge(_prestige_badge, Game.prestige_points)
	if e.spec_open():
		_spec_btn.tooltip_text = tr("Specializzazioni\n%d punti") % e.spec_points_left()
		_spec_btn.disabled = false
		_set_badge(_spec_badge, e.spec_points_left())
		_spec_lock.visible = false
	else:
		_spec_btn.tooltip_text = tr("Specializzazioni\nsi aprono quando compri un nuovo quartiere")
		_spec_btn.disabled = true
		_spec_badge.visible = false
		_spec_lock.visible = true

	# --- barra delle risorse ---
	_date_label.text = Game.date_text()
	_region_label.text = (tr("%s, città n. %d    ") % [tr(B.REGIONS[Game.region]["name"]), Game.city_number]).strip_edges()
	_res["coins"].text = Game.fmt(e.coins)
	_res["coins_rate"].text = "+%s/s" % _rate(e.coins_rate)
	_res["materials"].text = Game.fmt(e.materials)
	_res["materials_rate"].text = "+%s/s" % _rate(e.materials_rate)
	_res["citizens"].text = str(roundi(e.citizens))
	_res["citizens_rate"].text = tr("lavoratori richiesti: %d") % roundi(e.workers_needed)
	_res["energy"].text = "%d / %d" % [roundi(e.energy_use), roundi(e.energy_prod)]
	_res["happiness"].text = str(roundi(e.happiness))
	_set_resource_tooltips(e)

	# --- barra di costruzione ---
	for type in _build_buttons:
		var b: Button = _build_buttons[type]
		var d: Dictionary = B.BUILDINGS[type]
		var name_l: Label = b.get_meta("name")
		name_l.text = tr(d["name"])
		var locked := false
		var cost_text := ""
		var c := Vector2.ZERO
		if d.has("spec_node"):
			# costruzione unica: compare solo quando la specializzazione la sblocca
			b.visible = e.is_unlocked(type)
		if d.has("spec_node") and b.visible and e.count_of(type) > 0:
			cost_text = tr("già costruita")
			b.disabled = true
			b.set_pressed_no_signal(false)
		elif e.is_unlocked(type):
			b.set_tip(tr(d["name"]), _rules(type))
			c = e.next_build_cost(type)
			b.disabled = not e.can_afford(c)
		else:
			cost_text = tr("%s tot.") % Game.fmt(d["unlock_total"])
			b.set_tip(tr(d["name"]), [["lock", tr("Si sblocca a %s monete guadagnate in questa città") % Game.fmt(d["unlock_total"]), ""],
				["coins", tr("Ora: %s") % Game.fmt(e.coins_total), ""]] + _rules(type))
			b.disabled = true
			locked = true
		if cost_text == "":
			b.set_pressed_no_signal(city.mode == CityView.Mode.BUILD and city.build_type == type)
		# tutorial: solo quello che chiede il passo attuale, e il pulsante giusto ha l'alone giallo
		if not _tutorial.build_allowed(type):
			b.disabled = true
		var glow := _tutorial.highlighted(type) and not b.disabled
		b.theme_type_variation = "BuildButtonGlow" if glow else "BuildButton"
		_style_build_button(b, locked)
		_set_cost(b, c.x, c.y, cost_text)
	if city.mode == CityView.Mode.BUILD and not _tutorial.build_allowed(city.build_type):
		city.set_mode(CityView.Mode.SELECT)

	# --- obiettivi ---
	for i in _obj_labels.size():
		if i < Game.obj.active.size():
			_obj_labels[i].text = Game.obj.text_of(Game.obj.active[i], Game)
			_obj_bars[i].value = Game.obj.progress_of(Game, i)
	Ui.set_text(_ach_btn, tr("Traguardi %d/%d") % [Game.obj.achievements.size(), Objectives.ACHIEVEMENTS.size()])

	_refresh_info()

	if _debug_box.visible:
		var m := e.multipliers()
		var next_tok := ""
		if Game.minigame_unlocked() and Game.event.is_empty():
			next_tok = Game.fmt_time(maxf(0.0, Game.event_wait) / Game.speed)
		_debug_label.text = tr("Velocità tempo: x%d\nTempo di gioco: %s\nMonete totali: %s\nMoltiplicatori:\n  felicità x%.2f\n  energia x%.2f\n  lavoratori x%.2f\nProssimo evento: %s\nMinigiochi sbloccati: %d/%d\nCurva salvata in:\n%s") % [
			int(Game.speed), Game.fmt_time(e.play_time), Game.fmt(e.coins_total),
			m["felicità"], m["energia"], m["lavoratori"], next_tok, Game.minigames_unlocked.size(), B.MINIGAME_ORDER.size(),
			ProjectSettings.globalize_path(Game.LOG_PATH)]


## Pallino con i punti: nascosto quando i punti sono 0
func _set_badge(badge: PanelContainer, n: int) -> void:
	badge.visible = n > 0
	(badge.get_meta("label") as Label).text = str(n)


## Colori del pulsante di costruzione disattivato o bloccato (icona più chiara e lucchetto)
func _style_build_button(b: Button, locked: bool) -> void:
	var name_l: Label = b.get_meta("name")
	name_l.add_theme_color_override("font_color", Ui.DISABLED_TEXT if b.disabled else Ui.TEXT)
	(b.get_meta("icon") as TextureRect).modulate = Color(1, 1, 1, 0.45) if locked else Color.WHITE
	(b.get_meta("lock") as TextureRect).visible = locked


static func _rate(r: float) -> String:
	return "%.1f" % r if r < 100.0 else Game.fmt(r)


## Aggiorna il pannello a destra. La visibilità dei pulsanti si cambia solo se serve davvero:
## nasconderli anche per un istante (questo succede 10 volte al secondo) annulla il clic in corso.
func _refresh_info() -> void:
	_vis = {"upgrade": false, "move": false, "remove": false, "district": false, "branches": false}
	_fill_info()
	for pair in [[_upgrade_btn, "upgrade"], [_move_btn, "move"], [_remove_btn, "remove"], [_district_btn, "district"], [_branch_box, "branches"]]:
		var btn: Control = pair[0]
		if btn.visible != _vis[pair[1]]:
			btn.visible = _vis[pair[1]]


func _fill_info() -> void:
	var e: Economy = Game.eco
	var pos := city.selected
	var sections: Array = []   # [titolo, testo, colore] per il pannello di un edificio
	var rules: Array = []      # regole brevi con icona sotto il testo: [icona, testo, tono]
	var welcome := false
	_bulldoze_btn.set_pressed_no_signal(city.mode == CityView.Mode.BULLDOZE)
	_set_cost(_overlay_btn, 0, 0, tr(city.overlay_name()))
	_info_text.visible = true
	_info_icon.texture = null
	if city.mode == CityView.Mode.BUILD:
		var d: Dictionary = B.BUILDINGS[city.build_type]
		_info_icon.texture = _building_tex(city.build_type)
		_info_title.text = tr("Costruisci: ") + tr(d["name"])
		var how := tr("Clic su un lotto libero · Esc per smettere")
		if city.build_type == "strada":
			how = tr("Tieni premuto e trascina · Esc per smettere")
		else:
			how += tr("\nVerde = posto migliore, rosso = rende poco")
		var est := ""
		if not city.hover_preview.is_empty():
			est = tr("\n\nQui: %s") % Game.eco.value_text(city.build_type, city.hover_preview["value"])
			for n in city.hover_preview["notes"]:
				est += "\n  " + n
		_info_text.text = how + est
		rules = _rules(city.build_type)
	elif city.mode == CityView.Mode.MOVE:
		_info_icon.texture = Ui.icon("move", 32)
		_info_title.text = tr("Sposta edificio")
		_info_text.text = tr("Clic sul lotto di arrivo · Esc per annullare")
	elif city.mode == CityView.Mode.BULLDOZE:
		_info_icon.texture = Ui.icon("bulldozer", 32)
		_info_title.text = tr("Ruspa")
		_info_text.text = tr("Clic o trascina per togliere · Esc per smettere")
		rules = [["coins", tr("Ti ridà tutto quello che hai speso"), "pos"],
			["road", tr("Trascinando togli solo strade o solo edifici (come il primo lotto)"), ""],
			["lock", tr("L'ingresso non si può togliere"), ""]]
	elif not e.in_grid(pos):
		welcome = true
		_info_title.text = tr("Benvenuto")
		_info_text.text = tr("Gli edifici funzionano solo se toccano una strada collegata all'ingresso (a sinistra).\nParti dalla strada, poi case e negozi lungo la strada.\n\nClic sinistro: seleziona/costruisci\nQ/E o tasto destro: ruota\nRotellina: zoom\nWASD: sposta la vista\nV: cambia vista a colori")
	elif not e.district_exists(e.district_of(pos)):
		_info_title.text = tr("Fuori dalla città")
		_info_text.text = tr("In questa regione c'è meno spazio: questo quartiere non esiste.")
	elif not e.cell_unlocked(pos):
		var dist := e.district_of(pos)
		_info_icon.texture = Ui.icon("lock", 32)
		_info_title.text = tr("Quartiere da comprare")
		_info_text.text = tr("Nuovo quartiere da %dx%d lotti") % [B.DISTRICT_SIZE, B.DISTRICT_SIZE]
		if not e.spec_open():
			rules = [["specpoints", tr("Il primo quartiere comprato apre le specializzazioni"), "pos"]]
		_district_btn.text = tr("Compra: %s materiali") % Game.fmt(e.district_cost(dist))
		_district_btn.disabled = e.materials < e.district_cost(dist)
		_vis["district"] = true
	elif not e.buildings.has(pos):
		_info_title.text = tr("Lotto libero")
		_info_text.text = tr("Scegli un edificio nella barra in basso")
	else:
		var b: Dictionary = e.buildings[pos]
		var bd: Dictionary = B.BUILDINGS[b["type"]]
		_info_icon.texture = _building_tex(b["type"])
		if b["type"] == "strada":
			var viale: bool = b["level"] >= 2
			_info_title.text = tr("Viale") if viale else tr("Strada")
			if pos == B.ENTRANCE:
				_info_title.text += tr(" (ingresso)")
			var vb := roundi((B.VIALE_SHOP_BONUS + e.spec_value("viale")) * 100)
			_info_text.text = e.building_output.get(pos, "")
			if viale:
				rules.append(["shop", tr("Viale: +%d%% ai negozi che lo toccano") % vb, "pos"])
			else:
				rules.append(["upgrade", tr("Diventa viale (tasto U): +%d%% ai negozi che lo toccano") % vb, "pos"])
			if not e.connected_roads.has(pos):
				rules.append(["warning", tr("Scollegata: non serve a nessun edificio"), "neg"])
			if e.can_upgrade(pos):
				var vc := e.upgrade_cost_at(pos)
				_upgrade_title.text = tr("Trasforma in viale")
				_upgrade_cost.text = _cost_text(vc)
				_upgrade_btn.disabled = not e.can_afford(vc)
				_vis["upgrade"] = true
			_vis["remove"] = pos != B.ENTRANCE
		else:
			_info_title.text = tr(bd["name"])
			_info_text.visible = false
			sections.append([tr("Categoria"), tr(bd["category"]), Ui.TEXT])
			sections.append([tr("Produzione"), e.building_output.get(pos, ""), Ui.TEXT])
			var notes: Array = e.building_notes.get(pos, [])
			if not notes.is_empty():
				sections.append([tr("Bonus e malus"), "", Ui.TEXT])
				for n in notes:
					var txt := str(n)
					sections.append(["", txt, Ui.POS_TEXT if txt.begins_with("+") else Ui.NEG_TEXT])
			if e.has_branches(b["type"]):
				_fill_branches(b["type"])
				_vis["branches"] = true
			_vis["move"] = true
			_vis["remove"] = true
	_actions_row.visible = _vis["move"] or _vis["remove"]
	# niente selezionato: il pannello non serve e lascia libera la città
	var show_panel: bool = not welcome
	if _info_panel.visible != show_panel:
		_info_panel.visible = show_panel
	_info_icon.visible = _info_icon.texture != null
	# la miniatura 3D è più larga di un'icona
	_info_icon.custom_minimum_size = Vector2(62, 36) if _info_icon.texture is ViewportTexture else Vector2(32, 32)
	_fill_sections(sections)
	_set_rules(rules)


## Le 3 righe dei rami: nome, gradi, effetto attuale e prossimo, pulsante con il costo.
## Le righe esistono sempre (si cambiano solo i testi), così il clic non si perde.
func _fill_branches(type: String) -> void:
	var e: Economy = Game.eco
	var brs: Array = B.BRANCHES[type]
	for i in _branch_rows.size():
		var r: Dictionary = _branch_rows[i]
		var br: Dictionary = brs[i]
		var g := e.branch_grade(type, i)
		(r["name"] as Label).text = tr(br["name"])
		(r["grade"] as Label).text = "●".repeat(g) + "○".repeat(B.BRANCH_GRADES - g)
		var btn: Button = r["btn"]
		if g >= B.BRANCH_GRADES:
			(r["effect"] as Label).text = B.branch_effect_text(br, g)
			Ui.set_text(btn, tr("Completo"))
			btn.disabled = true
		else:
			# effetto che avrai comprando il prossimo grado
			(r["effect"] as Label).text = "%s → %s" % [B.branch_effect_text(br, g) if g > 0 else "0", B.branch_effect_text(br, g + 1)]
			var c := e.branch_cost(type, i)
			Ui.set_text(btn, _short_cost(c))
			btn.tooltip_text = _cost_text(c)
			btn.disabled = not e.can_afford(c)


## Sezioni del pannello di un edificio (etichetta piccola grigia sopra, testo sotto; bonus in verde, malus in rosso).
## Si ricostruiscono solo quando il contenuto cambia.
func _fill_sections(sections: Array) -> void:
	var key := str(sections)
	if _info_sections.get_meta("key", "") == key:
		return
	_info_sections.set_meta("key", key)
	for c in _info_sections.get_children():
		c.queue_free()
	_info_sections.visible = not sections.is_empty()
	var box: VBoxContainer = null
	for sec in sections:
		if sec[0] != "":
			box = VBoxContainer.new()
			box.add_theme_constant_override("separation", 2)
			_info_sections.add_child(box)
			box.add_child(Ui.label(sec[0], "SmallLabel"))
		if sec[1] != "" and box != null:
			var l := Ui.label(sec[1], "StrongLabel", true)
			l.custom_minimum_size = Vector2(296, 0)
			l.add_theme_color_override("font_color", sec[2])
			box.add_child(l)


## Regole brevi di un tipo di edificio, una per riga con la sua icona: [icona, testo, tono].
## Numeri attuali: contano rami di potenziamento, specializzazioni e regione (non l'isolato).
func _rules(type: String) -> Array:
	var e: Economy = Game.eco
	var d: Dictionary = B.BUILDINGS[type]
	var viale_pct := roundi((B.VIALE_SHOP_BONUS + e.spec_value("viale")) * 100)
	var out: Array = []
	if type == "strada":
		out.append(["road", tr("Collega gli edifici all'ingresso"), ""])
		out.append(["warning", tr("Un edificio produce solo se tocca una strada collegata"), ""])
		out.append(["shop", tr("Viale: +%d%% ai negozi che lo toccano") % viale_pct, "pos"])
		return out
	if d.has("citizens"):
		var cit: float = d["citizens"] * (1.0 + e.spec_value("citizens")) * (1.0 + e.bval(type, "citizens"))
		out.append(["residents", tr("+%s abitanti: pagano le tasse e lavorano") % _num(cit), "pos"])
		out.append(["park", tr("Più felice vicino ai parchi"), "pos"])
		out.append(["sawmill", tr("Meno felice vicino a fabbriche e centrali"), "neg"])
	if d.has("coins"):
		var cb: float = d["customer_bonus"] + e.spec_value("customers") + e.bval(type, "customer_bonus")
		var cr: int = d["customer_range"] + int(e.bval(type, "customer_range"))
		out.append(["coins", tr("Produce monete"), ""])
		out.append(["house", tr("+%d%% per ogni casa entro %s di strada") % [roundi(cb * 100), _lots(cr)], "pos"])
		var cm: float = d["competition_malus"] - e.bval(type, "competition_less")
		if cm > 0.0001 and not e.mods.get("no_competition", false):
			out.append(["shop", tr("-%d%% per ogni negozio entro %s (max -%d%%)") % [roundi(cm * 100), _lots(d["competition_radius"]), roundi((1.0 - d["competition_min"]) * 100)], "neg"])
		out.append(["road", tr("+%d%% se tocca un viale") % viale_pct, "pos"])
	if d.has("materials"):
		out.append(["materials", tr("Produce materiali"), ""])
		if d["cluster_bonus"] > 0.0:
			var cl: float = (d["cluster_bonus"] + e.spec_value("cluster") + e.bval(type, "cluster")) * e.mods.get("cluster_mult", 1.0)
			out.append(["sawmill", tr("+%d%% per ogni fabbrica intorno (anche in diagonale)") % roundi(cl * 100), "pos"])
	if d.has("energy"):
		var en: float = d["energy"] * (1.0 + e.spec_value("energy")) * (1.0 + e.bval(type, "energy"))
		out.append(["energy", tr("+%s energia agli edifici entro %s") % [_num(en), _lots(d["energy_radius"] + int(e.bval(type, "radius")))], "pos"])
	if d.has("happiness"):
		var hv: float = (d["happiness"] + e.bval(type, "happiness")) * (1.0 + e.spec_value("park"))
		out.append(["happiness", tr("+%s felicità alle case entro %s") % [_num(hv), _lots(d["happiness_radius"] + int(e.bval(type, "radius")))], "pos"])
	if d.has("unhappiness"):
		var uv: float = maxf(0.0, d["unhappiness"] - e.bval(type, "unhappiness_less")) * maxf(0.0, 1.0 + e.spec_value("unhappiness"))
		if uv > 0.0:
			out.append(["happiness", tr("-%s felicità alle case entro %s") % [_num(uv), _lots(d["unhappiness_radius"])], "neg"])
	if d["workers"] > 0.0:
		out.append(["residents", tr("Servono %s lavoratori") % _num(d["workers"] * e.upkeep(type)), ""])
	if d["energy_use"] > 0.0:
		out.append(["energy", tr("Usa %s energia (senza: rende il %d%%)") % [_num(d["energy_use"] * e.upkeep(type)), roundi(B.UNPOWERED_MULT * 100)], ""])
	if d.get("unique", false):
		out.append(["lock", tr("Una sola per città"), ""])
	else:
		out.append([Ui.BUILDING_ICON.get(type, "house"), tr("+%d%% con %d uguali attaccati (isolato)") % [roundi(B.GROUP_BONUS * 100), int(e.mods.get("group_size", B.GROUP_SIZE))], "pos"])
	return out


## Regole sotto il testo del pannello a destra (si ricostruiscono solo se cambiano)
func _set_rules(rows: Array) -> void:
	var key := str(rows)
	if _info_rules.get_meta("key", "") == key:
		return
	_info_rules.set_meta("key", key)
	for c in _info_rules.get_children():
		c.queue_free()
	_info_rules.visible = not rows.is_empty()
	if not rows.is_empty():
		_info_rules.add_child(Ui.rules_box("", rows, 296))


## "1 lotto" o "N lotti"
static func _lots(n: int) -> String:
	return TranslationServer.translate("1 lotto") if n == 1 else TranslationServer.translate("%d lotti") % n


## Numero senza decimali inutili (5 -> "5", 3.6 -> "3.6")
static func _num(v: float) -> String:
	return str(roundi(v)) if is_equal_approx(v, roundf(v)) else "%.1f" % v


## Spiegazione delle risorse in alto (passando il mouse), con il moltiplicatore attuale
func _set_resource_tooltips(e: Economy) -> void:
	var m := e.multipliers()
	_res["coins_row"].set_tip(tr("Monete"), [
		["upgrade", tr("Servono per costruire e potenziare"), ""],
		["residents", tr("Arrivano dalle tasse degli abitanti"), ""],
		["shop", tr("e dai negozi"), ""]])
	_res["materials_row"].set_tip(tr("Materiali"), [
		["sawmill", tr("Arrivano dalle fabbriche"), ""],
		["lock", tr("Servono per comprare quartieri e alcuni edifici"), ""]])
	_res["citizens_row"].set_tip(tr("Abitanti"), [
		["coins", tr("Ognuno paga %s monete/s di tasse") % _num(B.TAX_PER_CITIZEN), ""],
		["shop", tr("Lavorano in negozi e fabbriche"), ""],
		["warning", tr("Pochi lavoratori: negozi e fabbriche rendono meno (ora x%.2f)") % m["lavoratori"], "neg" if m["lavoratori"] < 0.995 else ""]])
	_res["energy_row"].set_tip(tr("Energia: usata / prodotta"), [
		["powerplant", tr("Arriva da ingresso e centrali, solo entro il loro raggio"), ""],
		["warning", tr("Se ne usi troppa: chi la usa rende meno (ora x%.2f)") % m["energia"], "neg" if m["energia"] < 0.995 else ""],
		["warning", tr("Fuori dal raggio: rende il %d%%") % roundi(B.UNPOWERED_MULT * 100), ""]])
	_res["happiness_row"].set_tip(tr("Felicità media delle case"), [
		["happiness", tr("Moltiplica tutta la produzione (ora x%.2f)") % m["felicità"], ""],
		["happiness", tr("0 = x0.5 · 50 = x1 · 100 = x1.25"), ""],
		["park", tr("Sale vicino ai parchi"), "pos"],
		["sawmill", tr("Scende vicino a fabbriche e centrali"), "neg"]])


## Cosa vogliono dire i colori della vista attuale (compare nelle notizie quando si cambia vista)
func _overlay_legend() -> String:
	match city.overlay:
		CityView.Overlay.HAPPINESS:
			return tr("Vista felicità: rosso = case tristi, verde = case felici")
		CityView.Overlay.ENERGY:
			return tr("Vista energia: giallo = lotti con energia")
		CityView.Overlay.ROADS:
			return tr("Vista collegamenti: blu = collegato, rosso = scollegato")
	return tr("Vista normale")
