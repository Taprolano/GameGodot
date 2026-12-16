extends Control
## Finestra del prestige: fondare una nuova città in un'altra regione
## e comprare i bonus permanenti con i punti prestigio.

const B = preload("res://scripts/balance.gd")

var _points_chip: PanelContainer
var _found_label: Label
var _region_buttons := {}
var _region_desc := {}   # regione -> Button
var _tree_rows := {}        # nodo -> {"name", "level", "effect", "button", "max"}


## Disposizione e stile dal mockup "Finestra Prestigio" del canvas di design
func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var w: Dictionary = Ui.make_window(self, tr("Prestigio"), "prestige", queue_free)
	_points_chip = Ui.header_chip("", "prestige")
	(w["header_right"] as HBoxContainer).add_child(_points_chip)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 40)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	(w["body"] as VBoxContainer).add_child(cols)

	# --- colonna sinistra: nuova città ---
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 0.9
	left.add_theme_constant_override("separation", 16)
	cols.add_child(left)
	left.add_child(Ui.icon_row("plains", tr("Fonda una nuova città"), "SectionLabel", 40, 12))
	_found_label = Ui.label("", "", true)
	left.add_child(_found_label)
	var keep := HBoxContainer.new()
	keep.add_theme_constant_override("separation", 16)
	left.add_child(keep)
	for pair in [[tr("Si perdono: edifici, potenziamenti, specializzazioni, monete, materiali, quartieri, obiettivi in corso."), Ui.NEG_BG, Ui.NEG_TEXT],
			[tr("Restano: punti prestigio, bonus comprati, traguardi, minigiochi sbloccati e record."), Ui.POS_BG, Ui.POS_TEXT]]:
		var p := PanelContainer.new()
		var st := Ui.box(pair[1], 16)
		st.set_content_margin_all(16)
		p.add_theme_stylebox_override("panel", st)
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var l := Ui.label(pair[0], "StrongLabel", true)
		l.add_theme_color_override("font_color", pair[2])
		p.add_child(l)
		keep.add_child(p)
	left.add_child(Ui.label(tr("Scegli la regione della nuova città:"), "SubtitleLabel"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	left.add_child(grid)
	for r in B.REGION_ORDER:
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 100)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_on_region.bind(r))
		var h := HBoxContainer.new()
		h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		h.offset_left = 16
		h.offset_right = -12
		h.offset_bottom = -4
		h.add_theme_constant_override("separation", 12)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(h)
		var ic := TextureRect.new()
		ic.texture = Ui.icon(Ui.REGION_ICON[r], 48)
		ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(ic)
		var tv := VBoxContainer.new()
		tv.alignment = BoxContainer.ALIGNMENT_CENTER
		tv.add_theme_constant_override("separation", 0)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(tv)
		var nl := Ui.label(tr(B.REGIONS[r]["name"]), "SubtitleLabel")
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_child(nl)
		var dl := Ui.label(tr(B.REGIONS[r]["desc"]), "SmallLabel", true)
		dl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_child(dl)
		grid.add_child(b)
		_region_buttons[r] = b
		_region_desc[r] = dl

	cols.add_child(VSeparator.new())

	# --- colonna destra: bonus permanenti ---
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	cols.add_child(right)
	right.add_child(Ui.icon_row("prestige", tr("Bonus permanenti"), "SectionLabel", 40, 12))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 10)
	scroll.add_child(rows)
	for node in B.PRESTIGE_TREE_ORDER:
		var row := PanelContainer.new()
		row.theme_type_variation = "RowPanel"
		rows.add_child(row)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 16)
		row.add_child(h)
		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", 0)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(tv)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 12)
		tv.add_child(top)
		var nl := Ui.label("", "SubtitleLabel")
		top.add_child(nl)
		var lv := Ui.label("", "SmallLabel")
		lv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(lv)
		var ef := Ui.label("", "SmallLabel", true)
		ef.add_theme_color_override("font_color", Ui.TEXT)
		tv.add_child(ef)
		var b := Ui.button("", "PrestigeButton", "", 40)
		b.custom_minimum_size.x = 170
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(_on_buy.bind(node))
		h.add_child(b)
		var mx := Ui.chip(tr("Massimo"), "ok", "check")
		h.add_child(mx)
		_tree_rows[node] = {"name": nl, "level": lv, "effect": ef, "button": b, "max": mx}
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and ke.physical_keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			queue_free()


func _refresh() -> void:
	var gain := Game.prestige_gain()
	if Game.prestige_available():
		_found_label.text = tr("Fondando ora guadagni %d punti prestigio.\n(Crescono con le monete guadagnate in questa città, ora %s, ma il doppio delle monete non dà il doppio dei punti.)") % [gain, Game.fmt(Game.eco.coins_total)]
	else:
		_found_label.text = tr("Disponibile quando hai comprato tutti i %d quartieri della regione (ora ne hai %d).\nPunti che guadagneresti adesso: %d") % [
			Game.eco.districts_total(), Game.eco.districts.size(), gain]
	for r in _region_buttons:
		var open := Game.region_open(r)
		_region_buttons[r].disabled = not Game.prestige_available() or not open
		(_region_desc[r] as Label).text = tr(B.REGIONS[r]["desc"]) if open else tr("Si sblocca dalla città n. %d") % B.REGIONS[r]["city"]
	Ui.set_chip_text(_points_chip, tr("Punti prestigio: %d") % Game.prestige_points)
	_points_chip.tooltip_text = tr("Punti prestigio: %d     Città fondate: %d     Regione attuale: %s") % [
		Game.prestige_points, Game.city_number, tr(B.REGIONS[Game.region]["name"])]
	for node in _tree_rows:
		var d: Dictionary = B.PRESTIGE_TREE[node]
		var lvl := Game.tree_level(node)
		var effect: String = tr(d["desc"]) % roundi(Game.tree_value(node))
		var next: String = tr(d["desc"]) % roundi(d["value"])
		var row: Dictionary = _tree_rows[node]
		(row["name"] as Label).text = tr(d["name"])
		(row["level"] as Label).text = tr("liv. %d/%d") % [lvl, d["max"]]
		(row["effect"] as Label).text = tr("ora: %s   |   ogni livello: %s") % [effect, next]
		var btn: Button = row["button"]
		var maxed: bool = lvl >= d["max"]
		btn.visible = not maxed
		(row["max"] as Control).visible = maxed
		if not Game.tree_open(node):
			btn.text = tr("Dalla città n. %d") % d["city"]
			btn.disabled = true
		elif not maxed:
			var c := B.tree_cost(node, lvl)
			btn.text = tr("Compra: %d punti") % c
			btn.disabled = Game.prestige_points < c


func _on_region(r: String) -> void:
	if Game.do_prestige(r):
		_refresh()


func _on_buy(node: String) -> void:
	Game.buy_tree(node)
	_refresh()
