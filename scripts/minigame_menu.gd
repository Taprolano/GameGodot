extends Control
## Elenco dei minigiochi: si sceglie quale giocare (costa un gettone).

const B = preload("res://scripts/balance.gd")

signal play(id: String)

var _tokens_label: Label
var _buttons := {}   # id -> Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var t := Theme.new()
	t.default_font_size = 18
	theme = t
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
	var v := VBoxContainer.new()
	margin.add_child(v)
	var title := Label.new()
	title.text = tr("Minigiochi")
	title.add_theme_font_size_override("font_size", 28)
	v.add_child(title)
	_tokens_label = Label.new()
	v.add_child(_tokens_label)
	for id in B.MINIGAME_ORDER:
		var d: Dictionary = B.MINIGAMES[id]
		var row := HBoxContainer.new()
		v.add_child(row)
		var l := Label.new()
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var rec := ""
		if Game.minigame_records.has(id):
			rec = tr("   (record %d%%)") % roundi(Game.minigame_records[id] * 100)
		if Game.minigame_unlocked(id):
			l.text = tr("%s  [%s]  %s%s") % [tr(d["name"]), tr(d["kind"]), tr(d["desc"]), rec]
		else:
			l.text = tr("%s  [%s]  si sblocca a %s monete guadagnate") % [tr(d["name"]), tr(d["kind"]), Game.fmt(d["unlock"])]
			l.modulate = Color(1, 1, 1, 0.5)
		row.add_child(l)
		var b := Button.new()
		b.text = tr("Gioca")
		b.custom_minimum_size = Vector2(120, 40)
		b.pressed.connect(_on_play.bind(id))
		row.add_child(b)
		_buttons[id] = b
	var close := Button.new()
	close.text = tr("Chiudi (Esc)")
	close.custom_minimum_size = Vector2(0, 48)
	close.pressed.connect(queue_free)
	v.add_child(close)


func _process(_delta: float) -> void:
	_tokens_label.text = tr("Gettoni: %d/%d  (ogni partita ne usa uno, si ricaricano col tempo)") % [floori(Game.tokens), Game.tokens_max()]
	for id in _buttons:
		_buttons[id].disabled = not Game.can_start_minigame(id)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and ke.physical_keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			queue_free()


func _on_play(id: String) -> void:
	play.emit(id)
	queue_free()
