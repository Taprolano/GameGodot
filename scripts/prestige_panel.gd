extends Control
## Finestra del prestige: fondare una nuova città in un'altra regione
## e comprare i bonus permanenti con i punti prestigio.

const B = preload("res://scripts/balance.gd")

var _points_label: Label
var _found_label: Label
var _region_buttons := {}   # regione -> Button
var _tree_rows := {}        # nodo -> {"label": Label, "button": Button}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var theme_res := Theme.new()
	theme_res.default_font_size = 18
	theme = theme_res

	var bg := ColorRect.new()
	bg.color = Color(0.08, 0.1, 0.14, 0.9)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 40)
	add_child(margin)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 40)
	margin.add_child(cols)

	# --- colonna sinistra: nuova città ---
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(left)
	var t1 := Label.new()
	t1.text = tr("Fonda una nuova città")
	t1.add_theme_font_size_override("font_size", 28)
	left.add_child(t1)
	_found_label = Label.new()
	_found_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(_found_label)
	var keep := Label.new()
	keep.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	keep.text = tr("Si perdono: edifici, livelli, monete, materiali, quartieri.\nRestano: punti prestigio, bonus comprati, minigiochi sbloccati e record.\n\nScegli la regione della nuova città:")
	left.add_child(keep)
	for r in B.REGION_ORDER:
		var b := Button.new()
		b.text = tr("%s - %s") % [tr(B.REGIONS[r]["name"]), tr(B.REGIONS[r]["desc"])]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 48)
		b.pressed.connect(_on_region.bind(r))
		left.add_child(b)
		_region_buttons[r] = b

	# --- colonna destra: albero dei bonus ---
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right)
	var t2 := Label.new()
	t2.text = tr("Bonus permanenti")
	t2.add_theme_font_size_override("font_size", 28)
	right.add_child(t2)
	_points_label = Label.new()
	right.add_child(_points_label)
	for node in B.PRESTIGE_TREE_ORDER:
		var row := HBoxContainer.new()
		right.add_child(row)
		var l := Label.new()
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var b := Button.new()
		b.custom_minimum_size = Vector2(150, 40)
		b.pressed.connect(_on_buy.bind(node))
		row.add_child(b)
		_tree_rows[node] = {"label": l, "button": b}

	var close := Button.new()
	close.text = tr("Chiudi (Esc)")
	close.custom_minimum_size = Vector2(0, 48)
	close.pressed.connect(queue_free)
	right.add_child(close)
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
		_found_label.text = tr("Fondando ora guadagni %d punti prestigio.\n(I punti crescono con le monete guadagnate in questa città: %s)") % [gain, Game.fmt(Game.eco.coins_total)]
	else:
		_found_label.text = tr("Disponibile quando hai comprato %d quartieri (ora ne hai %d).\nPunti che guadagneresti adesso: %d") % [
			B.PRESTIGE_UNLOCK_DISTRICTS, Game.eco.districts.size(), gain]
	for r in _region_buttons:
		_region_buttons[r].disabled = not Game.prestige_available()
	_points_label.text = tr("Punti prestigio: %d     Città fondate: %d     Regione attuale: %s") % [
		Game.prestige_points, Game.city_number, tr(B.REGIONS[Game.region]["name"])]
	for node in _tree_rows:
		var d: Dictionary = B.PRESTIGE_TREE[node]
		var lvl := Game.tree_level(node)
		var effect: String = tr(d["desc"]) % roundi(Game.tree_value(node))
		var next: String = tr(d["desc"]) % roundi(d["value"])
		var row: Dictionary = _tree_rows[node]
		(row["label"] as Label).text = tr("%s  (liv. %d/%d)\n  ora: %s   |   ogni livello: %s") % [tr(d["name"]), lvl, d["max"], effect, next]
		var btn: Button = row["button"]
		if lvl >= d["max"]:
			btn.text = tr("Massimo")
			btn.disabled = true
		else:
			var c := B.tree_cost(node, lvl)
			btn.text = tr("Compra: %d punti") % c
			btn.disabled = Game.prestige_points < c


func _on_region(r: String) -> void:
	if Game.do_prestige(r):
		_refresh()


func _on_buy(node: String) -> void:
	Game.buy_tree(node)
	_refresh()
