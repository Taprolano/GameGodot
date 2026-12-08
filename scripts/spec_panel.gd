extends Control
## Finestra delle specializzazioni: 3 alberi (ecologica, industriale, turistica),
## al massimo 2 per città. Ogni nodo costa 1 punto; i punti vengono dalle monete guadagnate.

const B = preload("res://scripts/balance.gd")

var _points_label: Label
var _tree_labels := {}      # albero -> Label (stato e look)
var _node_buttons := {}     # nodo -> Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var theme_res := Theme.new()
	theme_res.default_font_size = 17
	theme = theme_res

	var bg := ColorRect.new()
	bg.color = Color(0.08, 0.1, 0.14, 0.92)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 30)
	add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	margin.add_child(v)

	var title := Label.new()
	title.text = tr("Specializzazioni della città")
	title.add_theme_font_size_override("font_size", 28)
	v.add_child(title)
	var rules := Label.new()
	rules.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rules.text = tr("Puoi scegliere al massimo 2 specializzazioni per città, e non si può cambiare idea. Ogni nodo costa 1 punto; il primo punto arriva a %s monete guadagnate, poi uno ogni volta che raddoppiano. Più nodi compri in un albero, più la città cambia aspetto. Con una nuova città (prestige) si riparte da zero.") % Game.fmt(B.SPEC_FIRST_POINT)
	v.add_child(rules)
	_points_label = Label.new()
	_points_label.add_theme_font_size_override("font_size", 20)
	v.add_child(_points_label)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 24)
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(cols)
	for tree in B.SPEC_TREE_ORDER:
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 6)
		cols.add_child(col)
		var tn := Label.new()
		tn.text = tr(B.SPEC_TREES[tree]["name"])
		tn.add_theme_font_size_override("font_size", 24)
		col.add_child(tn)
		var td := Label.new()
		td.text = tr(B.SPEC_TREES[tree]["desc"])
		td.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(td)
		var ts := Label.new()
		col.add_child(ts)
		_tree_labels[tree] = ts
		for tier in B.SPEC_TIER_NEED.size():
			var tl := Label.new()
			tl.text = tr("Livello %d") % (tier + 1) if tier == 0 else tr("Livello %d (servono %d punti spesi qui)") % [tier + 1, B.SPEC_TIER_NEED[tier]]
			tl.modulate = Color(0.75, 0.8, 0.9)
			col.add_child(tl)
			for id in B.SPEC_NODES:
				var n: Dictionary = B.SPEC_NODES[id]
				if n["tree"] != tree or n["tier"] != tier:
					continue
				var b := Button.new()
				b.alignment = HORIZONTAL_ALIGNMENT_LEFT
				b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				b.custom_minimum_size = Vector2(0, 52)
				b.pressed.connect(_on_buy.bind(id))
				col.add_child(b)
				_node_buttons[id] = b

	var close := Button.new()
	close.text = tr("Chiudi (Esc)")
	close.custom_minimum_size = Vector2(0, 44)
	close.pressed.connect(queue_free)
	v.add_child(close)
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and ke.physical_keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			queue_free()


func _refresh() -> void:
	var e = Game.eco
	if e.spec_open():
		var next: float = B.SPEC_FIRST_POINT * pow(B.SPEC_POINT_FACTOR, B.spec_points_earned(e.coins_total))
		_points_label.text = tr("Punti da spendere: %d     Prossimo punto a %s monete guadagnate (ora %s)") % [
			e.spec_points_left(), Game.fmt(next), Game.fmt(e.coins_total)]
	else:
		_points_label.text = tr("Si sblocca dopo il primo quartiere comprato")
	var chosen: Array = e.spec_trees_chosen()
	for tree in _tree_labels:
		var state := ""
		if chosen.has(tree):
			state = tr("Scelta  -  nodi %d/8  -  aspetto %d/3") % [e.spec_spent(tree), e.spec_stage(tree)]
		elif chosen.size() >= B.SPEC_MAX_TREES:
			state = tr("Bloccata: hai già scelto 2 specializzazioni")
		else:
			state = tr("Non scelta")
		(_tree_labels[tree] as Label).text = state
	for id in _node_buttons:
		var n: Dictionary = B.SPEC_NODES[id]
		var b: Button = _node_buttons[id]
		var owned: bool = e.spec_nodes.has(id)
		b.text = ("[x] " if owned else "") + tr(n["name"]) + "\n" + tr(n["desc"])
		b.disabled = owned or e.spec_can_buy(id) != ""
		b.modulate = Color(0.6, 1.0, 0.6) if owned else Color.WHITE


func _on_buy(id: String) -> void:
	Game.buy_spec(id)
	_refresh()
