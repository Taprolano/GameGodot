extends Control
## Base comune dei minigiochi: schermata a tutto schermo, titolo, tempo,
## area di gioco al centro, schermata finale con il premio.
## Ogni minigioco estende questo script e riempie le funzioni "da riscrivere".
## Disegno: le funzioni draw_* di Godot dentro _draw_game() (coordinate locali).
## Input: clic e tocco arrivano a _on_press(pos) già in coordinate locali.

const B = preload("res://scripts/balance.gd")

var game_id := ""
var area := Rect2()         # zona di gioco (in coordinate locali)
var time_limit := 0.0       # 0 = nessun limite di tempo
var time_left := 0.0
var running := true
var rng := RandomNumberGenerator.new()
var _status: Label
var _hint: Label
var _title: Label
var _time_chip: PanelContainer
var _time_label: Label

## Colori della schermata dei minigiochi (mockup "Minigioco in corso")
const BG_COLOR := Color("#CDEBE4")


# ---------------- da riscrivere nei minigiochi ----------------
func _setup() -> void:
	pass

func _update(_delta: float) -> void:
	pass

func _draw_game() -> void:
	pass

func _on_press(_pos: Vector2) -> void:
	pass

func _on_drag(_pos: Vector2) -> void:
	pass

## Tasto del mouse (o dito) sollevato: serve ai minigiochi con "tieni premuto"
func _on_release(_pos: Vector2) -> void:
	pass

func _on_key(_key: Key) -> void:
	pass

## Esc durante la partita: chiude subito con il risultato fatto fin qui
func _quit() -> void:
	finish()

## Testo della riga in alto (oltre al tempo)
func _status_text() -> String:
	return ""

## Risultato da 0 a 1 quando la partita finisce
func _result() -> float:
	return 0.0

## Riga che descrive com'è andata, nella schermata finale
func _result_text() -> String:
	return ""
# ---------------------------------------------------------------


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	rng.randomize()
	# barra in alto (mockup "Minigioco in corso"): icona e nome, stato al centro, tempo a destra
	var bar := PanelContainer.new()
	bar.theme_type_variation = "HudBar"
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	bar.offset_left = 24
	bar.offset_right = -24
	bar.offset_top = 24
	bar.custom_minimum_size = Vector2(0, 80)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bar)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	bar.add_child(h)
	var left := Ui.icon_row(Ui.MINIGAME_ICON.get(game_id, "mg_wheel"), tr(B.MINIGAMES[game_id]["name"]) if B.MINIGAMES.has(game_id) else "", "SectionLabel", 40, 14)
	left.custom_minimum_size.x = 360
	h.add_child(left)
	_title = left.get_child(1)
	_status = Ui.label("", "StrongLabel")
	_status.add_theme_font_override("font", Ui.font("Nunito", 800))
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(_status)
	_time_chip = PanelContainer.new()
	var ts := Ui.box(Ui.PANEL, Ui.R_PILL, Ui.PANEL_BORDER, 2)
	ts.content_margin_left = 22
	ts.content_margin_right = 22
	ts.content_margin_top = 6
	ts.content_margin_bottom = 6
	_time_chip.add_theme_stylebox_override("panel", ts)
	_time_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var tr_ := Ui.icon_row("clock", "", "HudNumber", 28, 10)
	tr_.alignment = BoxContainer.ALIGNMENT_END
	_time_label = tr_.get_child(1)
	_time_label.add_theme_font_size_override("font_size", 28)
	_time_chip.add_child(tr_)
	var right := HBoxContainer.new()
	right.custom_minimum_size.x = 360
	right.alignment = BoxContainer.ALIGNMENT_END
	right.add_child(_time_chip)
	h.add_child(right)
	# riga di suggerimento in basso, su una pillola
	var hint_box := PanelContainer.new()
	var hs := Ui.box(Ui.PANEL, Ui.R_PILL, Ui.PANEL_BORDER, 2)
	hs.content_margin_left = 24
	hs.content_margin_right = 24
	hs.content_margin_top = 10
	hs.content_margin_bottom = 10
	hint_box.add_theme_stylebox_override("panel", hs)
	hint_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hint_box)
	_hint = Ui.label("", "SmallLabel")
	_hint.text = (tr(B.MINIGAMES[game_id]["desc"]) if B.MINIGAMES.has(game_id) else "") + tr("   (Esc: termina subito)")
	hint_box.add_child(_hint)
	hint_box.resized.connect(func(): hint_box.position = Vector2((size.x - hint_box.size.x) / 2.0, size.y - hint_box.size.y - 30))
	resized.connect(func(): hint_box.position = Vector2((size.x - hint_box.size.x) / 2.0, size.y - hint_box.size.y - 30))
	resized.connect(_layout)
	_layout()
	time_left = time_limit
	_setup()


func _layout() -> void:
	# area di gioco: rettangolo centrale lasciando spazio sopra e sotto
	area = Rect2(Vector2(120, 124), size - Vector2(240, 214))


func _process(delta: float) -> void:
	if running:
		if time_limit > 0.0:
			time_left -= delta
			if time_left <= 0.0:
				time_left = 0.0
				finish()
		if running:
			_update(delta)
	_time_chip.visible = time_limit > 0.0
	if time_limit > 0.0:
		var sec := ceili(time_left)
		_time_label.text = "%d:%02d" % [sec / 60, sec % 60]
	_status.text = _status_text()
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BG_COLOR)
	_draw_game()


func _gui_input(event: InputEvent) -> void:
	if not running:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_on_press(mb.position)
			else:
				_on_release(mb.position)
			accept_event()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if mm.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_on_drag(mm.position)
			accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if not running and event is InputEventKey and (event as InputEventKey).pressed \
			and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		queue_free()
		return
	if running and event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo:
			if ke.physical_keycode == KEY_ESCAPE:
				get_viewport().set_input_as_handled()
				_quit()
			else:
				_on_key(ke.physical_keycode)


## Chiude la partita e mostra il premio
func finish() -> void:
	if not running:
		return
	running = false
	var text: String = Game.finish_minigame(game_id, clampf(_result(), 0.0, 1.0), _result_text())
	_show_result(text)


## Per i minigiochi che danno un bonus a tempo invece dei minuti di produzione
func finish_boost(mult: float, minutes: float, line: String) -> void:
	if not running:
		return
	running = false
	_show_result(Game.finish_minigame_boost(game_id, mult, minutes, line))


func _show_result(text: String) -> void:
	# mockup "Minigioco, risultato": sfondo scuro, pannello con coppa, esito e Torna in città
	var dim := ColorRect.new()
	dim.color = Ui.BACKDROP
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Ui.panel_style(Ui.R_PANEL, Ui.PANEL, Vector4(40, 36, 40, 36)))
	panel.custom_minimum_size = Vector2(560, 0)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	panel.add_child(v)
	var ic := TextureRect.new()
	ic.texture = Ui.icon("achievements", 64)
	ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	v.add_child(ic)
	var l := Ui.label(text, "SubtitleLabel", true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size = Vector2(480, 0)
	v.add_child(l)
	var close := Ui.button(tr("Torna alla città"), "PrimaryButton", "", 64)
	close.custom_minimum_size.x = 320
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(queue_free)
	v.add_child(close)


## Grandezza della città da 0 (un solo quartiere) a 1 (tutti i quartieri):
## i minigiochi la usano per diventare più difficili
func city_level() -> float:
	var total := B.DISTRICT_COSTS.size()
	if total <= 1:
		return 0.0
	return clampf(float(Game.eco.districts.size() - 1) / float(total - 1), 0.0, 1.0)


# ---------------- aiuti per il disegno ----------------
func draw_text_center(pos: Vector2, text: String, font_size := 20, color := Ui.TEXT) -> void:
	var font := get_theme_default_font()
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, pos + Vector2(-w / 2.0, font_size / 3.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


## Griglia quadrata centrata nell'area: restituisce [origine, lato della cella]
func grid_layout(cols: int, rows: int, rect: Rect2 = Rect2()) -> Array:
	var r := rect if rect.size != Vector2.ZERO else area
	var cell := floorf(minf(r.size.x / cols, r.size.y / rows))
	var origin := r.position + (r.size - Vector2(cols, rows) * cell) / 2.0
	return [origin, cell]
