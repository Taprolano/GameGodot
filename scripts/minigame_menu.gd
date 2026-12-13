extends Control
## Elenco dei minigiochi: record, sblocchi e dove compaiono in città.
## Non si giocano da qui: si giocano cliccando il fumetto dell'evento sopra l'edificio.

const B = preload("res://scripts/balance.gd")

var _event_chip: PanelContainer


## Disposizione e stile dal mockup "Finestra Minigiochi" del canvas di design
func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var w: Dictionary = Ui.make_window(self, tr("Minigiochi"), "mg_wheel", queue_free)
	_event_chip = Ui.header_chip("", "mg_wheel")
	(w["header_right"] as HBoxContainer).add_child(_event_chip)
	var v: VBoxContainer = w["body"]
	v.add_theme_constant_override("separation", 8)
	v.add_child(Ui.label(tr("I minigiochi compaiono in città come fumetti sopra un edificio: cliccali prima che spariscano."), "SmallLabel", true))
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	v.add_child(head)
	var cols := [[tr("Minigioco"), 0, true], [tr("Tipo"), 150, false], [tr("Record"), 260, false], [tr("Dove compare"), 200, false]]
	for c in cols:
		var l := Ui.label(c[0], "SmallLabel")
		l.custom_minimum_size.x = c[1]
		if c[2]:
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var pad := Control.new()
			pad.custom_minimum_size.x = 56   # sotto il nome, non sotto l'icona
			head.add_child(pad)
		head.add_child(l)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	for id in B.MINIGAME_ORDER:
		var d: Dictionary = B.MINIGAMES[id]
		var unlocked: bool = Game.minigame_unlocked(id)
		var row := PanelContainer.new()
		row.theme_type_variation = "RowPanel"
		if not unlocked:
			var rs := Ui.box(Ui.INSET, Ui.R_BUTTON, Ui.PANEL_BORDER, 2)
			rs.content_margin_left = 16
			rs.content_margin_right = 16
			rs.content_margin_top = 8
			rs.content_margin_bottom = 8
			row.add_theme_stylebox_override("panel", rs)
		list.add_child(row)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 16)
		row.add_child(h)
		var ic := TextureRect.new()
		ic.texture = Ui.icon(Ui.MINIGAME_ICON.get(id, "mg_wheel"), 40)
		ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if not unlocked:
			ic.modulate = Color(1, 1, 1, 0.5)
		h.add_child(ic)
		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", 0)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(tv)
		tv.add_child(Ui.label(tr(d["name"]), "SubtitleLabel"))
		tv.add_child(Ui.label(tr(d["desc"]), "SmallLabel", true))
		var kind := Ui.chip(tr(d["kind"]), "lock" if not unlocked else "kind")
		var kb := HBoxContainer.new()
		kb.custom_minimum_size.x = 150
		kb.add_child(kind)
		h.add_child(kb)
		var rec := ""
		if not unlocked:
			rec = tr("si sblocca a %s monete guadagnate") % Game.fmt(d["unlock"])
		elif Game.minigame_records.has(id):
			rec = tr("record %d%%") % roundi(Game.minigame_records[id] * 100)
		var rl := Ui.icon_row("" if unlocked else "lock", rec, "StrongLabel", 18, 6)
		rl.custom_minimum_size.x = 260
		(rl.get_child(rl.get_child_count() - 1) as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		(rl.get_child(rl.get_child_count() - 1) as Label).custom_minimum_size.x = 230
		h.add_child(rl)
		var where: Array = []
		for t in B.MINIGAME_SPOTS.get(id, []):
			where.append(tr("Incrocio") if t == "incrocio" else tr(B.BUILDINGS[t]["name"]))
		var wl := Ui.label(", ".join(where), "StrongLabel", true)
		wl.custom_minimum_size.x = 200
		wl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(wl)


func _process(_delta: float) -> void:
	if Game.event.is_empty():
		Ui.set_chip_text(_event_chip, tr("Nessun evento in città"))
	else:
		Ui.set_chip_text(_event_chip, tr("In città ora: %s (%d s)") % [tr(B.MINIGAMES[Game.event["id"]]["name"]), ceili(Game.event["left"])])


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and ke.physical_keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			queue_free()
