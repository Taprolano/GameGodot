extends Control
## Finestra delle specializzazioni: 3 alberi (ecologica, industriale, turistica),
## al massimo 2 per città. Ogni nodo costa 1 punto; i punti vengono dalle monete guadagnate.

const B = preload("res://scripts/balance.gd")

var _points_label: Label
var _points_chip: PanelContainer
var _tree_chips := {}       # albero -> chip di stato
var _tree_headers := {}     # albero -> PanelContainer dell'intestazione colorata
var _node_buttons := {}     # nodo -> Button


## Disposizione e stile dal mockup "Finestra Specializzazioni" del canvas di design
func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var w: Dictionary = Ui.make_window(self, tr("Specializzazioni della città"), "specpoints", queue_free)
	_points_chip = Ui.header_chip("", "specpoints")
	(w["header_right"] as HBoxContainer).add_child(_points_chip)
	var v: VBoxContainer = w["body"]
	var rules := Ui.label(tr("In ogni città puoi scegliere al massimo 2 specializzazioni (alberi) e non puoi cambiarle. Ogni nodo costa 1 punto. Il primo punto arriva quando compri un nuovo quartiere, poi ne arriva uno ogni volta che le monete guadagnate in questa città si moltiplicano per 1,5. I livelli 2 e 3 di un albero si aprono dopo aver speso lì 2 e 5 punti. Più nodi compri in un albero, più la città cambia aspetto. Con una nuova città (prestige) nodi e punti ripartono da zero."), "", true)
	v.add_child(rules)
	_points_label = Ui.label("", "SmallLabel", true)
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
		var color: Color = Ui.SPEC_COLOR[tree]
		var card := PanelContainer.new()
		var cs := Ui.box(Ui.WHITE, Ui.R_PANEL, Ui.PANEL_BORDER, 2)
		card.add_theme_stylebox_override("panel", cs)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_stretch_ratio = 1.0
		card.custom_minimum_size = Vector2(0, 0)
		cols.add_child(card)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 10)
		card.add_child(col)
		# intestazione colorata: icona in un cerchio bianco, nome, stato
		var head := PanelContainer.new()
		var hs := Ui.box(color, 0)
		hs.corner_radius_top_left = 0
		hs.corner_radius_top_right = 0
		hs.content_margin_left = 18
		hs.content_margin_right = 18
		hs.content_margin_top = 12
		hs.content_margin_bottom = 12
		head.add_theme_stylebox_override("panel", hs)
		col.add_child(head)
		_tree_headers[tree] = head
		var hh := HBoxContainer.new()
		hh.add_theme_constant_override("separation", 12)
		head.add_child(hh)
		var circle := PanelContainer.new()
		var circ := Ui.box(Ui.WHITE, Ui.R_PILL)
		circ.set_content_margin_all(4)
		circle.add_theme_stylebox_override("panel", circ)
		var ic := TextureRect.new()
		ic.texture = Ui.icon(Ui.SPEC_ICON[tree], 36)
		circle.add_child(ic)
		hh.add_child(circle)
		# nome e stato uno sotto l'altro: lo stato può essere lungo e non deve allargare la colonna
		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", 4)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hh.add_child(tv)
		var tn := Ui.label(tr(B.SPEC_TREES[tree]["name"]), "SectionLabel")
		tn.add_theme_color_override("font_color", Ui.WHITE)
		tv.add_child(tn)
		var chip := Ui.chip("", "off")
		chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		tv.add_child(chip)
		_tree_chips[tree] = chip
		var inner := MarginContainer.new()
		for side in ["margin_left", "margin_right"]:
			inner.add_theme_constant_override(side, 20)
		inner.add_theme_constant_override("margin_bottom", 20)
		col.add_child(inner)
		var iv := VBoxContainer.new()
		iv.add_theme_constant_override("separation", 10)
		inner.add_child(iv)
		iv.add_child(Ui.label(tr(B.SPEC_TREES[tree]["desc"]), "", true))
		iv.add_child(HSeparator.new())
		for tier in B.SPEC_TIER_NEED.size():
			iv.add_child(Ui.label(tr("Livello %d") % (tier + 1) if tier == 0 else tr("Livello %d (servono %d punti spesi qui)") % [tier + 1, B.SPEC_TIER_NEED[tier]], "SmallLabel", true))
			var row := HFlowContainer.new()
			row.alignment = FlowContainer.ALIGNMENT_CENTER
			row.add_theme_constant_override("h_separation", 12)
			row.add_theme_constant_override("v_separation", 12)
			iv.add_child(row)
			for id in B.SPEC_NODES:
				var n: Dictionary = B.SPEC_NODES[id]
				if n["tree"] != tree or n["tier"] != tier:
					continue
				var b := Button.new()
				b.custom_minimum_size = Vector2(112, 84)
				b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
				b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
				b.add_theme_font_size_override("font_size", 15)
				b.pressed.connect(_on_buy.bind(id))
				row.add_child(b)
				_node_buttons[id] = b
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and ke.physical_keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			queue_free()


func _refresh() -> void:
	var e = Game.eco
	Ui.set_chip_text(_points_chip, tr("Punti: %d") % e.spec_points_left())
	if e.spec_open():
		var next: float = B.spec_next_point(e.coins_total, e.spec_start)
		_points_label.text = tr("Punti da spendere: %d     Prossimo punto a %s monete guadagnate (ora %s)") % [
			e.spec_points_left(), Game.fmt(next), Game.fmt(e.coins_total)]
	else:
		_points_label.text = tr("Si aprono quando compri un nuovo quartiere")
	var chosen: Array = e.spec_trees_chosen()
	for tree in _tree_chips:
		var blocked: bool = not chosen.has(tree) and chosen.size() >= B.SPEC_MAX_TREES
		if chosen.has(tree):
			Ui.set_chip(_tree_chips[tree], tr("Scelta  -  nodi %d/8  -  aspetto %d/3") % [e.spec_spent(tree), e.spec_stage(tree)], "ok")
		elif blocked:
			Ui.set_chip(_tree_chips[tree], tr("Bloccata: hai già scelto 2 specializzazioni"), "lock")
		else:
			Ui.set_chip(_tree_chips[tree], tr("Non scelta"), "off")
		# albero bloccato: solo il fondo dell'intestazione si spegne, il testo resta leggibile
		var hs: StyleBoxFlat = (_tree_headers[tree] as PanelContainer).get_theme_stylebox("panel")
		var base: Color = Ui.SPEC_COLOR[tree]
		hs.bg_color = base.lerp(Ui.DISABLED_DARK, 0.55) if blocked else base
	for id in _node_buttons:
		var n: Dictionary = B.SPEC_NODES[id]
		var b: Button = _node_buttons[id]
		var owned: bool = e.spec_nodes.has(id)
		var why: String = e.spec_can_buy(id)
		var color: Color = Ui.SPEC_COLOR[n["tree"]]
		b.text = tr(n["name"])
		b.tooltip_text = tr(n["desc"]) + ("" if why == "" or owned else "\n" + why)
		b.disabled = owned or why != ""
		# stati del mockup: comprato (pieno, testo bianco), disponibile (bordo del colore dell'albero), bloccato (grigio)
		var only_points: bool = why == tr("Nessun punto specializzazione disponibile")
		var st: StyleBoxFlat
		if owned:
			st = _node_style(color, color, 3)
			st.border_color = Color(Ui.TEXT, 0.35)
			st.border_width_left = 0
			st.border_width_right = 0
			st.border_width_top = 0
			b.icon = Ui.icon("check", 16)
			b.add_theme_color_override("font_disabled_color", Ui.WHITE)
		elif why == "" or only_points:
			st = _node_style(Ui.WHITE, color, 3)
			b.icon = null
			b.add_theme_color_override("font_disabled_color", Ui.TEXT)
		else:
			st = _node_style(Ui.DISABLED, Ui.DISABLED_DARK, 3)
			b.icon = Ui.icon("lock", 16)
			b.add_theme_color_override("font_disabled_color", Ui.DISABLED_TEXT)
		for s in ["normal", "hover", "disabled"]:
			b.add_theme_stylebox_override(s, st)
		var pressed_st := st.duplicate()
		pressed_st.border_width_bottom = 4
		pressed_st.expand_margin_top = -3
		b.add_theme_stylebox_override("pressed", pressed_st)


func _node_style(bg: Color, border: Color, w: int) -> StyleBoxFlat:
	var st := Ui.box(bg, Ui.R_ICON_BUTTON, border, w, 4)
	st.set_content_margin_all(8)
	return st


func _on_buy(id: String) -> void:
	Game.buy_spec(id)
	_refresh()
