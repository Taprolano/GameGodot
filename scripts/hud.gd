extends CanvasLayer
## Interfaccia 2D sopra la città: risorse, pulsanti di costruzione,
## pannello dell'edificio selezionato, minigioco, pannello di debug.

const B = preload("res://scripts/balance.gd")
const CityView = preload("res://scripts/city_view.gd")
const MinigameMenu = preload("res://scripts/minigame_menu.gd")
const Economy = preload("res://scripts/economy.gd")
const PrestigePanel = preload("res://scripts/prestige_panel.gd")
const Objectives = preload("res://scripts/objectives.gd")
const Tutorial = preload("res://scripts/tutorial.gd")
const SpecPanel = preload("res://scripts/spec_panel.gd")

var city: CityView

var _res_label: Label
var _build_buttons := {}   # tipo -> Button
var _minigame_btn: Button
var _info_title: Label
var _info_text: Label
var _upgrade_btn: Button
var _move_btn: Button
var _remove_btn: Button
var _bulldoze_btn: Button
var _overlay_btn: Button
var _prestige_btn: Button
var _obj_labels: Array = []
var _obj_bars: Array = []
var _ach_btn: Button
var _tutorial: Tutorial
var _spec_btn: Button
var _vis := {}   # pulsanti del pannello a destra che devono essere visibili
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
	# va a capo da solo quando i pulsanti non stanno in una riga (con tutto sbloccato sono tanti)
	var hb := HFlowContainer.new()
	hb.alignment = FlowContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("h_separation", 8)
	hb.add_theme_constant_override("v_separation", 6)
	bottom.add_child(hb)
	var sel_btn := Button.new()
	sel_btn.text = tr("Seleziona\n(Esc)")
	sel_btn.custom_minimum_size = Vector2(110, 64)
	sel_btn.pressed.connect(func(): city.set_mode(CityView.Mode.SELECT))
	hb.add_child(sel_btn)
	for type in B.BUILD_ORDER:
		var b := Button.new()
		b.custom_minimum_size = Vector2(130, 64)
		b.toggle_mode = true
		b.pressed.connect(_on_build_pressed.bind(type))
		hb.add_child(b)
		_build_buttons[type] = b
	_bulldoze_btn = Button.new()
	_bulldoze_btn.text = tr("Ruspa\n(togli strade)")
	_bulldoze_btn.toggle_mode = true
	_bulldoze_btn.custom_minimum_size = Vector2(120, 64)
	_bulldoze_btn.pressed.connect(func(): city.set_mode(CityView.Mode.BULLDOZE))
	hb.add_child(_bulldoze_btn)
	_overlay_btn = Button.new()
	_overlay_btn.custom_minimum_size = Vector2(140, 64)
	_overlay_btn.pressed.connect(func(): city.cycle_overlay())
	hb.add_child(_overlay_btn)
	_minigame_btn = Button.new()
	_minigame_btn.custom_minimum_size = Vector2(170, 64)
	_minigame_btn.pressed.connect(_on_minigame_pressed)
	hb.add_child(_minigame_btn)

	# --- pannello informazioni a destra ---
	var info := PanelContainer.new()
	info.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	info.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	info.grow_vertical = Control.GROW_DIRECTION_END
	info.offset_top = 190
	info.offset_right = -10
	info.custom_minimum_size = Vector2(330, 0)
	root.add_child(info)
	var iv := VBoxContainer.new()
	info.add_child(iv)
	_info_title = Label.new()
	_info_title.add_theme_font_size_override("font_size", 22)
	iv.add_child(_info_title)
	# i pulsanti stanno sopra il testo, così non si spostano quando il testo cambia lunghezza
	_upgrade_btn = Button.new()
	_upgrade_btn.custom_minimum_size = Vector2(0, 52)
	_upgrade_btn.add_theme_font_size_override("font_size", 18)
	_upgrade_btn.pressed.connect(func(): Game.upgrade(city.selected))
	iv.add_child(_upgrade_btn)
	_move_btn = Button.new()
	_move_btn.text = tr("Sposta (gratis)")
	_move_btn.pressed.connect(func(): city.set_mode(CityView.Mode.MOVE))
	iv.add_child(_move_btn)
	_remove_btn = Button.new()
	_remove_btn.text = tr("Togli strada (rimborso completo)")
	_remove_btn.pressed.connect(func(): Game.remove_road(city.selected))
	iv.add_child(_remove_btn)
	_district_btn = Button.new()
	_district_btn.pressed.connect(func(): Game.buy_district(Game.eco.district_of(city.selected)))
	iv.add_child(_district_btn)
	_info_text = Label.new()
	_info_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_text.custom_minimum_size = Vector2(310, 0)
	iv.add_child(_info_text)

	# --- pannello debug a sinistra (F1 per nasconderlo) ---
	_debug_box = PanelContainer.new()
	_debug_box.position = Vector2(10, 330)
	_debug_box.visible = false   # F1 per mostrarlo
	root.add_child(_debug_box)
	var dv := VBoxContainer.new()
	_debug_box.add_child(dv)
	var dt := Label.new()
	dt.text = tr("DEBUG (F1 mostra/nasconde)")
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
	add_c.text = tr("+1000 monete")
	add_c.pressed.connect(func(): Game.eco.add_coins(1000.0))
	row2.add_child(add_c)
	var add_m := Button.new()
	add_m.text = tr("+100 materiali")
	add_m.pressed.connect(_on_add_materials)
	row2.add_child(add_m)
	var tut := Button.new()
	tut.text = tr("Rifai il tutorial")
	tut.pressed.connect(func(): _tutorial.restart())
	dv.add_child(tut)
	var mg_all := Button.new()
	mg_all.text = tr("Sblocca minigiochi + gettoni")
	mg_all.pressed.connect(_on_debug_minigames)
	dv.add_child(mg_all)
	var rich := Button.new()
	rich.text = tr("x100 tutto (prova prestige)")
	rich.pressed.connect(_on_debug_rich)
	dv.add_child(rich)
	var reset := Button.new()
	reset.text = tr("Azzera partita")
	reset.pressed.connect(_on_reset_pressed)
	dv.add_child(reset)
	_debug_label = Label.new()
	_debug_label.add_theme_font_size_override("font_size", 15)
	dv.add_child(_debug_label)

	# --- obiettivi, in alto a sinistra ---
	var ob := PanelContainer.new()
	ob.position = Vector2(10, 50)
	ob.custom_minimum_size = Vector2(380, 0)
	root.add_child(ob)
	var ov := VBoxContainer.new()
	ob.add_child(ov)
	var ot := Label.new()
	ot.text = tr("Obiettivi")
	ot.add_theme_font_size_override("font_size", 20)
	ov.add_child(ot)
	for i in B.OBJECTIVES_ACTIVE:
		var l := Label.new()
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(370, 0)
		l.add_theme_font_size_override("font_size", 15)
		ov.add_child(l)
		var bar := ProgressBar.new()
		bar.max_value = 1.0
		bar.custom_minimum_size = Vector2(370, 10)
		bar.show_percentage = false
		ov.add_child(bar)
		_obj_labels.append(l)
		_obj_bars.append(bar)
	_ach_btn = Button.new()
	_ach_btn.pressed.connect(_open_achievements)
	ov.add_child(_ach_btn)

	# --- menu principale, in alto a destra ---
	var menu_btn := Button.new()
	menu_btn.text = tr("Menu")
	menu_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	menu_btn.offset_left = -340
	menu_btn.offset_right = -240
	menu_btn.offset_top = 50
	menu_btn.offset_bottom = 110
	menu_btn.pressed.connect(func():
		Game.save_game()
		get_tree().change_scene_to_file("res://scenes/menu.tscn"))
	root.add_child(menu_btn)

	# --- prestige, in alto a destra ---
	_prestige_btn = Button.new()
	_prestige_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_prestige_btn.offset_left = -230
	_prestige_btn.offset_right = -10
	_prestige_btn.offset_top = 50
	_prestige_btn.offset_bottom = 110
	_prestige_btn.pressed.connect(_open_prestige)
	root.add_child(_prestige_btn)

	# --- specializzazioni, sotto il prestige ---
	_spec_btn = Button.new()
	_spec_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_spec_btn.offset_left = -230
	_spec_btn.offset_right = -10
	_spec_btn.offset_top = 120
	_spec_btn.offset_bottom = 180
	_spec_btn.pressed.connect(func():
		city.set_mode(CityView.Mode.SELECT)
		add_child(SpecPanel.new()))
	root.add_child(_spec_btn)

	# --- tutorial ---
	_tutorial = Tutorial.new()
	_tutorial.city = city
	root.add_child(_tutorial)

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
	city.hover_changed.connect(_refresh_info)
	if Game.pending_message != "":
		_show_notice(Game.pending_message)
		Game.pending_message = ""
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not (event as InputEventKey).echo:
		var key := (event as InputEventKey).physical_keycode
		if key == KEY_F1:
			_debug_box.visible = not _debug_box.visible
		elif key == KEY_U and city.mode == CityView.Mode.SELECT and Game.eco.buildings.has(city.selected):
			# U = potenzia l'edificio selezionato (più comodo del pulsante)
			Game.upgrade(city.selected)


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


func _on_debug_minigames() -> void:
	for id in B.MINIGAME_ORDER:
		if not Game.minigames_unlocked.has(id):
			Game.minigames_unlocked.append(id)
	Game.tokens = 99.0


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
	var overlay := ColorRect.new()
	overlay.color = Color(0.08, 0.1, 0.14, 0.9)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var v := VBoxContainer.new()
	v.position = Vector2(60, 40)
	overlay.add_child(v)
	var t := Label.new()
	t.text = tr("Traguardi permanenti: ognuno dà +%d%% a tutta la produzione, anche dopo il prestige") % roundi(B.ACHIEVEMENT_BONUS * 100)
	t.add_theme_font_size_override("font_size", 22)
	v.add_child(t)
	for id in Objectives.ACHIEVEMENTS:
		var l := Label.new()
		var got: bool = Game.obj.achievements.has(id)
		l.text = tr("%s  %s - %s") % [tr("[fatto]") if got else "[  ]", tr(Objectives.ACHIEVEMENTS[id][0]), tr(Objectives.ACHIEVEMENTS[id][1])]
		l.modulate = Color(0.6, 1, 0.6) if got else Color(1, 1, 1, 0.6)
		v.add_child(l)
	var close := Button.new()
	close.text = tr("Chiudi")
	close.custom_minimum_size = Vector2(200, 44)
	close.pressed.connect(overlay.queue_free)
	v.add_child(close)
	add_child(overlay)


func _open_prestige() -> void:
	city.set_mode(CityView.Mode.SELECT)
	add_child(PrestigePanel.new())


func _on_build_pressed(type: String) -> void:
	city.set_mode(CityView.Mode.BUILD, type)


func _on_minigame_pressed() -> void:
	city.set_mode(CityView.Mode.SELECT)
	var menu := MinigameMenu.new()
	menu.play.connect(_start_minigame)
	add_child(menu)


func _start_minigame(id: String) -> void:
	if not Game.start_minigame(id):
		return
	var mg: Control = load(B.MINIGAMES[id]["script"]).new()
	mg.set("game_id", id)
	add_child(mg)


func _cost_text(c: Vector2) -> String:
	var t := tr("%s monete") % Game.fmt(c.x)
	if c.y > 0.0:
		t += tr(" + %s mat.") % Game.fmt(c.y)
	return t


func _refresh() -> void:
	if city == null:
		return
	var e: Economy = Game.eco
	if Game.prestige_available():
		_prestige_btn.text = tr("Nuova città pronta!\n+%d punti prestigio") % Game.prestige_gain()
	else:
		_prestige_btn.text = tr("Prestigio\n%d punti") % Game.prestige_points
	_res_label.text = tr("%s, città n. %d    ") % [tr(B.REGIONS[Game.region]["name"]), Game.city_number] + tr("Monete %s (+%s/s)    Materiali %s (+%s/s)    Abitanti %d (lavoratori richiesti %d)    Energia %d/%d    Felicità %d") % [
		Game.fmt(e.coins), _rate(e.coins_rate), Game.fmt(e.materials), _rate(e.materials_rate),
		roundi(e.citizens), roundi(e.workers_needed), roundi(e.energy_use), roundi(e.energy_prod), roundi(e.happiness)]

	for type in _build_buttons:
		var b: Button = _build_buttons[type]
		var d: Dictionary = B.BUILDINGS[type]
		if d.has("spec_node"):
			# costruzione unica: compare solo quando la specializzazione la sblocca
			b.visible = e.is_unlocked(type)
			if b.visible and e.count_of(type) > 0:
				b.text = tr("%s\ngià costruita") % tr(d["name"])
				b.disabled = true
				b.set_pressed_no_signal(false)
				continue
		if e.is_unlocked(type):
			var c := e.next_build_cost(type)
			b.text = "%s\n%s" % [tr(d["name"]), _cost_text(c)]
			b.disabled = not e.can_afford(c)
		else:
			b.text = tr("%s\nsblocco a %s tot.") % [tr(d["name"]), Game.fmt(d["unlock_total"])]
			b.disabled = true
		b.set_pressed_no_signal(city.mode == CityView.Mode.BUILD and city.build_type == type)
		# tutorial: solo quello che chiede il passo attuale, e il pulsante giusto lampeggia
		if not _tutorial.build_allowed(type):
			b.disabled = true
		var glow := _tutorial.highlighted(type) and not b.disabled
		b.modulate = Color(1.0, 1.0, 0.55).lerp(Color.WHITE, 0.5 + 0.5 * sin(Time.get_ticks_msec() / 200.0)) if glow else Color.WHITE
	if city.mode == CityView.Mode.BUILD and not _tutorial.build_allowed(city.build_type):
		city.set_mode(CityView.Mode.SELECT)

	if e.spec_open():
		_spec_btn.text = tr("Specializzazioni\n%d punti") % e.spec_points_left()
		_spec_btn.disabled = false
	else:
		_spec_btn.text = tr("Specializzazioni\ndopo il 1° quartiere")
		_spec_btn.disabled = true
	if Game.minigame_unlocked():
		_minigame_btn.text = tr("Minigiochi\nGettoni %d/%d") % [floori(Game.tokens), Game.tokens_max()]
		_minigame_btn.disabled = Game.minigame_active
	else:
		_minigame_btn.text = tr("Minigiochi\nsblocco a %s tot.") % Game.fmt(B.MINIGAMES[B.MINIGAME_ORDER[0]]["unlock"])
		_minigame_btn.disabled = true
	if Game.boost_left > 0.0:
		_res_label.text += tr("    Bonus lotteria x%.1f (%s)") % [Game.boost_mult, Game.fmt_time(Game.boost_left)]

	for i in _obj_labels.size():
		if i < Game.obj.active.size():
			_obj_labels[i].text = Game.obj.text_of(Game.obj.active[i], Game)
			_obj_bars[i].value = Game.obj.progress_of(Game, i)
	_ach_btn.text = tr("Traguardi %d/%d") % [Game.obj.achievements.size(), Objectives.ACHIEVEMENTS.size()]

	_refresh_info()

	if _debug_box.visible:
		var m := e.multipliers()
		var next_tok := ""
		if Game.minigame_unlocked() and Game.tokens < Game.tokens_max():
			next_tok = Game.fmt_time((1.0 - fmod(Game.tokens, 1.0)) * B.TOKEN_RECHARGE_SEC / Game.speed)
		_debug_label.text = tr("Velocità tempo: x%d\nTempo di gioco: %s\nMonete totali: %s\nMoltiplicatori:\n  felicità x%.2f\n  energia x%.2f\n  lavoratori x%.2f\nProssimo gettone: %s\nMinigiochi sbloccati: %d/%d\nCurva salvata in:\n%s") % [
			int(Game.speed), Game.fmt_time(e.play_time), Game.fmt(e.coins_total),
			m["felicità"], m["energia"], m["lavoratori"], next_tok, Game.minigames_unlocked.size(), B.MINIGAME_ORDER.size(),
			ProjectSettings.globalize_path(Game.LOG_PATH)]


static func _rate(r: float) -> String:
	return "%.1f" % r if r < 100.0 else Game.fmt(r)


## Aggiorna il pannello a destra. La visibilità dei pulsanti si cambia solo se serve davvero:
## nasconderli anche per un istante (questo succede 10 volte al secondo) annulla il clic in corso.
func _refresh_info() -> void:
	_vis = {"upgrade": false, "move": false, "remove": false, "district": false}
	_fill_info()
	for pair in [[_upgrade_btn, "upgrade"], [_move_btn, "move"], [_remove_btn, "remove"], [_district_btn, "district"]]:
		var btn: Button = pair[0]
		if btn.visible != _vis[pair[1]]:
			btn.visible = _vis[pair[1]]


func _fill_info() -> void:
	var e: Economy = Game.eco
	var pos := city.selected
	_bulldoze_btn.set_pressed_no_signal(city.mode == CityView.Mode.BULLDOZE)
	_overlay_btn.text = tr("Vista (V)\n%s") % tr(city.overlay_name())
	if city.mode == CityView.Mode.BUILD:
		var d: Dictionary = B.BUILDINGS[city.build_type]
		_info_title.text = tr("Costruisci: ") + tr(d["name"])
		var how := tr("Clicca su un lotto libero del tuo quartiere.")
		if city.build_type == "strada":
			how = tr("Tieni premuto e trascina per costruire più lotti di strada.")
		else:
			how += tr("\nVerde = lotto migliore, rosso = rende poco o niente.")
		var est := ""
		if not city.hover_preview.is_empty():
			est = tr("\n\nQui: %s") % Game.eco.value_text(city.build_type, city.hover_preview["value"])
			for n in city.hover_preview["notes"]:
				est += tr("\n  ") + n
		_info_text.text = tr("%s\nEsc per smettere.\n\n%s%s") % [how, _describe(city.build_type), est]
		return
	if city.mode == CityView.Mode.MOVE:
		_info_title.text = tr("Sposta edificio")
		_info_text.text = tr("Clicca il lotto di destinazione.\nEsc per annullare.")
		return
	if city.mode == CityView.Mode.BULLDOZE:
		_info_title.text = tr("Ruspa")
		_info_text.text = tr("Clicca o trascina sulle strade per toglierle.\nTi vengono restituiti i soldi spesi.\nL'ingresso non si può togliere.\nEsc per smettere.")
		return
	if not e.in_grid(pos):
		_info_title.text = tr("Benvenuto")
		_info_text.text = tr("Gli edifici funzionano solo se toccano una strada collegata all'ingresso (a sinistra).\nParti dalla strada, poi case e negozi lungo la strada.\n\nClic sinistro: seleziona/costruisci\nQ/E o tasto destro: ruota\nRotellina: zoom\nWASD: sposta la vista\nV: cambia vista a colori")
		return
	if not e.district_exists(e.district_of(pos)):
		_info_title.text = tr("Fuori dalla città")
		_info_text.text = tr("In questa regione c'è meno spazio: questo quartiere non esiste.")
		return
	if not e.cell_unlocked(pos):
		var dist := e.district_of(pos)
		_info_title.text = tr("Quartiere da comprare")
		_info_text.text = tr("Allarga la città con un nuovo quartiere da %dx%d lotti.") % [B.DISTRICT_SIZE, B.DISTRICT_SIZE]
		_district_btn.text = tr("Compra: %s materiali") % Game.fmt(e.district_cost(dist))
		_district_btn.disabled = e.materials < e.district_cost(dist)
		_vis["district"] = true
		return
	if not e.buildings.has(pos):
		_info_title.text = tr("Lotto libero")
		_info_text.text = tr("Scegli un edificio dalla barra in basso.")
		return
	var b: Dictionary = e.buildings[pos]
	var bd: Dictionary = B.BUILDINGS[b["type"]]
	if b["type"] == "strada":
		var viale: bool = b["level"] >= 2
		_info_title.text = tr("Viale") if viale else tr("Strada")
		if pos == B.ENTRANCE:
			_info_title.text += tr(" (ingresso)")
		_info_text.text = "%s\n%s" % [e.building_output.get(pos, ""),
			tr("I negozi che toccano un viale rendono +%d%%.") % roundi(B.VIALE_SHOP_BONUS * 100) if viale else ""]
		if e.can_upgrade(pos):
			var vc := e.upgrade_cost_at(pos)
			_upgrade_btn.text = tr("Trasforma in viale (U): ") + _cost_text(vc)
			_upgrade_btn.disabled = not e.can_afford(vc)
			_vis["upgrade"] = true
		_vis["remove"] = pos != B.ENTRANCE
		return
	_info_title.text = tr("%s - livello %d") % [tr(bd["name"]), b["level"]]
	var next_ms := ""
	for ms in B.MILESTONES:
		if b["level"] < ms:
			next_ms = tr("\nAl livello %d la produzione raddoppia.") % ms
			break
	var notes_text := ""
	for n in e.building_notes.get(pos, []):
		notes_text += tr("\n  ") + n
	if notes_text != "":
		notes_text = tr("\n\nBonus e malus:") + notes_text
	_info_text.text = "%s\n%s%s%s" % [tr(bd["category"]), e.building_output.get(pos, ""), next_ms, notes_text]
	var uc := e.upgrade_cost_at(pos)
	_upgrade_btn.text = tr("Potenzia (U): ") + _cost_text(uc)
	_upgrade_btn.disabled = not e.can_afford(uc)
	_vis["upgrade"] = true
	_vis["move"] = true


func _describe(type: String) -> String:
	var d: Dictionary = B.BUILDINGS[type]
	var t := ""
	if type == "strada":
		t += tr("Collega gli edifici all'ingresso. Si può trasformare in viale. ")
	if d.has("citizens"):
		t += tr("Dà %d abitanti: pagano tasse e lavorano in negozi e industrie. ") % int(d["citizens"])
	if d.has("coins"):
		if d["competition_malus"] > 0.0:
			t += tr("Produce monete. +%d%% per ogni casa raggiungibile entro %d lotti di strada, -%d%% per ogni altro negozio entro %d lotti. ") % [
				roundi(d["customer_bonus"] * 100), d["customer_range"], roundi(d["competition_malus"] * 100), d["competition_radius"]]
		else:
			t += tr("Produce monete. +%d%% per ogni casa raggiungibile entro %d lotti di strada. ") % [
				roundi(d["customer_bonus"] * 100), d["customer_range"]]
	if d.has("materials"):
		if d["cluster_bonus"] > 0.0:
			t += tr("Produce materiali. +%d%% per ogni altra segheria accanto. ") % roundi(d["cluster_bonus"] * 100)
		else:
			t += tr("Produce materiali. ")
	if d.has("energy"):
		t += tr("Produce %d energia per gli edifici entro %d lotti. ") % [int(d["energy"]), d["energy_radius"]]
	if d.has("happiness"):
		t += tr("+%d felicità alle case entro %d lotti. ") % [int(d["happiness"]), d["happiness_radius"]]
	if d.has("unhappiness"):
		t += tr("-%d felicità alle case entro %d lotti. ") % [int(d["unhappiness"]), d["unhappiness_radius"]]
	if d["workers"] > 0.0:
		t += tr("Servono %d lavoratori. ") % int(d["workers"])
	if d["energy_use"] > 0.0:
		t += tr("Usa %d energia. ") % int(d["energy_use"])
	if d.get("unique", false):
		t += tr("Costruzione unica: una sola per città. ")
	elif type != "strada":
		t += tr("%d o più uguali attaccati: +%d%%.") % [B.GROUP_SIZE, roundi(B.GROUP_BONUS * 100)]
	return t
