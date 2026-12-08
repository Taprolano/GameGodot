extends CanvasLayer
## Interfaccia 2D sopra la città: risorse, pulsanti di costruzione,
## pannello dell'edificio selezionato, minigioco, pannello di debug.

const B = preload("res://scripts/balance.gd")
const CityView = preload("res://scripts/city_view.gd")
const MinigameCatch = preload("res://scripts/minigame_catch.gd")
const Economy = preload("res://scripts/economy.gd")

var city: CityView

var _res_label: Label
var _build_buttons := {}   # tipo -> Button
var _minigame_btn: Button
var _info_title: Label
var _info_text: Label
var _upgrade_btn: Button
var _move_btn: Button
var _district_btn: Button
var _debug_box: PanelContainer
var _debug_label: Label
var _notice: Label
var _notice_time := 0.0
var _refresh_timer := 0.0


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var theme := Theme.new()
	theme.default_font_size = 18
	root.theme = theme
	add_child(root)

	# --- barra risorse in alto ---
	var top := PanelContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	root.add_child(top)
	_res_label = Label.new()
	_res_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(_res_label)

	# --- barra costruzione in basso ---
	var bottom := PanelContainer.new()
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(bottom)
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 8)
	bottom.add_child(hb)
	var sel_btn := Button.new()
	sel_btn.text = "Seleziona\n(Esc)"
	sel_btn.custom_minimum_size = Vector2(120, 64)
	sel_btn.pressed.connect(func(): city.set_mode(CityView.Mode.SELECT))
	hb.add_child(sel_btn)
	for type in B.BUILD_ORDER:
		var b := Button.new()
		b.custom_minimum_size = Vector2(170, 64)
		b.toggle_mode = true
		b.pressed.connect(_on_build_pressed.bind(type))
		hb.add_child(b)
		_build_buttons[type] = b
	_minigame_btn = Button.new()
	_minigame_btn.custom_minimum_size = Vector2(190, 64)
	_minigame_btn.pressed.connect(_on_minigame_pressed)
	hb.add_child(_minigame_btn)

	# --- pannello informazioni a destra ---
	var info := PanelContainer.new()
	info.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	info.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	info.grow_vertical = Control.GROW_DIRECTION_BOTH
	info.custom_minimum_size = Vector2(330, 0)
	root.add_child(info)
	var iv := VBoxContainer.new()
	info.add_child(iv)
	_info_title = Label.new()
	_info_title.add_theme_font_size_override("font_size", 22)
	iv.add_child(_info_title)
	_info_text = Label.new()
	_info_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_text.custom_minimum_size = Vector2(310, 0)
	iv.add_child(_info_text)
	_upgrade_btn = Button.new()
	_upgrade_btn.pressed.connect(func(): Game.upgrade(city.selected))
	iv.add_child(_upgrade_btn)
	_move_btn = Button.new()
	_move_btn.text = "Sposta (gratis)"
	_move_btn.pressed.connect(func(): city.set_mode(CityView.Mode.MOVE))
	iv.add_child(_move_btn)
	_district_btn = Button.new()
	_district_btn.pressed.connect(func(): Game.buy_district(Game.eco.district_of(city.selected)))
	iv.add_child(_district_btn)

	# --- pannello debug a sinistra (F1 per nasconderlo) ---
	_debug_box = PanelContainer.new()
	_debug_box.position = Vector2(10, 60)
	root.add_child(_debug_box)
	var dv := VBoxContainer.new()
	_debug_box.add_child(dv)
	var dt := Label.new()
	dt.text = "DEBUG (F1 nasconde)"
	dv.add_child(dt)
	var speed_row := HBoxContainer.new()
	dv.add_child(speed_row)
	for s in [1.0, 10.0, 100.0]:
		var sb := Button.new()
		sb.text = "x%d" % int(s)
		sb.pressed.connect(_set_speed.bind(s))
		speed_row.add_child(sb)
	var row2 := HBoxContainer.new()
	dv.add_child(row2)
	var add_c := Button.new()
	add_c.text = "+1000 monete"
	add_c.pressed.connect(func(): Game.eco.add_coins(1000.0))
	row2.add_child(add_c)
	var add_m := Button.new()
	add_m.text = "+100 materiali"
	add_m.pressed.connect(_on_add_materials)
	row2.add_child(add_m)
	var reset := Button.new()
	reset.text = "Azzera partita"
	reset.pressed.connect(_on_reset_pressed)
	dv.add_child(reset)
	_debug_label = Label.new()
	_debug_label.add_theme_font_size_override("font_size", 15)
	dv.add_child(_debug_label)

	# --- avvisi ---
	_notice = Label.new()
	_notice.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_notice.position.y = 60
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.add_theme_font_size_override("font_size", 22)
	_notice.add_theme_color_override("font_outline_color", Color.BLACK)
	_notice.add_theme_constant_override("outline_size", 6)
	_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notice.grow_horizontal = Control.GROW_DIRECTION_BOTH
	root.add_child(_notice)

	Game.notify.connect(_show_notice)
	Game.city_changed.connect(_refresh)
	city.cell_clicked.connect(func(_c): _refresh())
	if Game.pending_message != "":
		_show_notice(Game.pending_message)
		Game.pending_message = ""
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and (event as InputEventKey).physical_keycode == KEY_F1:
		_debug_box.visible = not _debug_box.visible


func _process(delta: float) -> void:
	if _notice_time > 0.0:
		_notice_time -= delta
		_notice.modulate.a = clampf(_notice_time, 0.0, 1.0)
	_refresh_timer -= delta
	if _refresh_timer <= 0.0:
		_refresh_timer = 0.1
		_refresh()


func _show_notice(text: String) -> void:
	_notice.text = text
	_notice_time = 4.0


func _set_speed(s: float) -> void:
	Game.speed = s


func _on_add_materials() -> void:
	Game.eco.materials += 100.0


func _on_reset_pressed() -> void:
	Game.reset_game()
	city.selected = Vector2i(-1, -1)
	city.set_mode(CityView.Mode.SELECT)


func _on_build_pressed(type: String) -> void:
	city.set_mode(CityView.Mode.BUILD, type)


func _on_minigame_pressed() -> void:
	if not Game.start_minigame():
		return
	city.set_mode(CityView.Mode.SELECT)
	var mg := MinigameCatch.new()
	add_child(mg)


static func _cost_text(c: Vector2) -> String:
	var t := "%s monete" % Game.fmt(c.x)
	if c.y > 0.0:
		t += " + %s mat." % Game.fmt(c.y)
	return t


func _refresh() -> void:
	if city == null:
		return
	var e: Economy = Game.eco
	_res_label.text = "Monete %s (+%s/s)    Materiali %s (+%s/s)    Abitanti %d (lavoratori richiesti %d)    Energia %d/%d    Felicità %d" % [
		Game.fmt(e.coins), _rate(e.coins_rate), Game.fmt(e.materials), _rate(e.materials_rate),
		roundi(e.citizens), roundi(e.workers_needed), roundi(e.energy_use), roundi(e.energy_prod), roundi(e.happiness)]

	for type in _build_buttons:
		var b: Button = _build_buttons[type]
		var d: Dictionary = B.BUILDINGS[type]
		if e.is_unlocked(type):
			var c := e.next_build_cost(type)
			b.text = "%s\n%s" % [d["name"], _cost_text(c)]
			b.disabled = not e.can_afford(c)
		else:
			b.text = "%s\nsblocco a %s tot." % [d["name"], Game.fmt(d["unlock_total"])]
			b.disabled = true
		b.set_pressed_no_signal(city.mode == CityView.Mode.BUILD and city.build_type == type)

	if Game.minigame_unlocked():
		_minigame_btn.text = "Minigioco\nGettoni %d/%d" % [floori(Game.tokens), B.TOKENS_MAX]
		_minigame_btn.disabled = not Game.can_start_minigame()
	else:
		_minigame_btn.text = "Minigioco\nsblocco a %s tot." % Game.fmt(B.MINIGAME_UNLOCK_TOTAL)
		_minigame_btn.disabled = true

	_refresh_info()

	if _debug_box.visible:
		var m := e.multipliers()
		var next_tok := ""
		if Game.minigame_unlocked() and Game.tokens < B.TOKENS_MAX:
			next_tok = Game.fmt_time((1.0 - fmod(Game.tokens, 1.0)) * B.TOKEN_RECHARGE_SEC / Game.speed)
		_debug_label.text = "Velocità tempo: x%d\nTempo di gioco: %s\nMonete totali: %s\nMoltiplicatori:\n  felicità x%.2f\n  energia x%.2f\n  lavoratori x%.2f\nProssimo gettone: %s\nRecord minigioco: %d\nCurva salvata in:\n%s" % [
			int(Game.speed), Game.fmt_time(e.play_time), Game.fmt(e.coins_total),
			m["felicità"], m["energia"], m["lavoratori"], next_tok, Game.minigame_best,
			ProjectSettings.globalize_path(Game.LOG_PATH)]


static func _rate(r: float) -> String:
	return "%.1f" % r if r < 100.0 else Game.fmt(r)


func _refresh_info() -> void:
	var e: Economy = Game.eco
	var pos := city.selected
	_upgrade_btn.visible = false
	_move_btn.visible = false
	_district_btn.visible = false
	if city.mode == CityView.Mode.BUILD:
		var d: Dictionary = B.BUILDINGS[city.build_type]
		_info_title.text = "Costruisci: " + d["name"]
		_info_text.text = "Clicca su un lotto libero del tuo quartiere.\nEsc per smettere.\n\n" + _describe(city.build_type)
		return
	if city.mode == CityView.Mode.MOVE:
		_info_title.text = "Sposta edificio"
		_info_text.text = "Clicca il lotto di destinazione.\nEsc per annullare."
		return
	if not e.in_grid(pos):
		_info_title.text = "Benvenuto"
		_info_text.text = "Costruisci case e negozi.\nI negozi accanto alle case rendono di più.\n\nClic sinistro: seleziona/costruisci\nQ/E o tasto destro: ruota\nRotellina: zoom\nWASD: sposta la vista"
		return
	if not e.cell_unlocked(pos):
		var dist := e.district_of(pos)
		_info_title.text = "Quartiere da comprare"
		_info_text.text = "Allarga la città con un nuovo quartiere da %dx%d lotti." % [B.DISTRICT_SIZE, B.DISTRICT_SIZE]
		_district_btn.text = "Compra: %s materiali" % Game.fmt(e.district_cost(dist))
		_district_btn.disabled = e.materials < e.district_cost(dist)
		_district_btn.visible = true
		return
	if not e.buildings.has(pos):
		_info_title.text = "Lotto libero"
		_info_text.text = "Scegli un edificio dalla barra in basso."
		return
	var b: Dictionary = e.buildings[pos]
	var bd: Dictionary = B.BUILDINGS[b["type"]]
	_info_title.text = "%s - livello %d" % [bd["name"], b["level"]]
	var next_ms := ""
	for ms in B.MILESTONES:
		if b["level"] < ms:
			next_ms = "\nAl livello %d la produzione raddoppia." % ms
			break
	_info_text.text = "%s\n%s%s" % [bd["category"], e.building_output.get(pos, ""), next_ms]
	var uc := B.upgrade_cost(b["type"], b["level"])
	_upgrade_btn.text = "Potenzia: " + _cost_text(uc)
	_upgrade_btn.disabled = not e.can_afford(uc)
	_upgrade_btn.visible = true
	_move_btn.visible = true


static func _describe(type: String) -> String:
	var d: Dictionary = B.BUILDINGS[type]
	var t := ""
	if d.has("citizens"):
		t += "Dà %d abitanti: pagano tasse e lavorano in negozi e industrie. " % int(d["citizens"])
	if d.has("coins"):
		t += "Produce monete. +%d%% per ogni casa entro %d lotto. " % [roundi(d["house_bonus"] * 100), d["house_bonus_radius"]]
	if d.has("materials"):
		t += "Produce materiali. "
	if d.has("energy"):
		t += "Produce %d energia. " % int(d["energy"])
	if d.has("happiness"):
		t += "+%d felicità alle case entro %d lotti. " % [int(d["happiness"]), d["happiness_radius"]]
	if d.has("unhappiness"):
		t += "-%d felicità alle case entro %d lotti. " % [int(d["unhappiness"]), d["unhappiness_radius"]]
	if d["workers"] > 0.0:
		t += "Servono %d lavoratori. " % int(d["workers"])
	if d["energy_use"] > 0.0:
		t += "Usa %d energia. " % int(d["energy_use"])
	return t
