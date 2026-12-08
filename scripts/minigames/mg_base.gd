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
	var t := Theme.new()
	t.default_font_size = 20
	theme = t
	_status = Label.new()
	_status.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_status.offset_top = 15
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.add_theme_font_size_override("font_size", 26)
	add_child(_status)
	_hint = Label.new()
	_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_hint.offset_top = -40
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.text = (tr(B.MINIGAMES[game_id]["desc"]) if B.MINIGAMES.has(game_id) else "") + tr("   (Esc: termina subito)")
	add_child(_hint)
	resized.connect(_layout)
	_layout()
	time_left = time_limit
	_setup()


func _layout() -> void:
	# area di gioco: rettangolo centrale lasciando spazio sopra e sotto
	area = Rect2(Vector2(120, 70), size - Vector2(240, 130))


func _process(delta: float) -> void:
	if running:
		if time_limit > 0.0:
			time_left -= delta
			if time_left <= 0.0:
				time_left = 0.0
				finish()
		if running:
			_update(delta)
	var title: String = tr(B.MINIGAMES[game_id]["name"]) if B.MINIGAMES.has(game_id) else ""
	var t := title
	if time_limit > 0.0:
		t += tr("  -  Tempo %d") % ceili(time_left)
	var extra := _status_text()
	if extra != "":
		t += "  -  " + extra
	_status.text = t
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.1, 0.12, 0.18, 0.95))
	_draw_game()


func _gui_input(event: InputEvent) -> void:
	if not running:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_on_press(mb.position)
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
	var panel := PanelContainer.new()
	add_child(panel)
	var v := VBoxContainer.new()
	panel.add_child(v)
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 24)
	v.add_child(l)
	var close := Button.new()
	close.text = tr("Torna alla città")
	close.custom_minimum_size = Vector2(0, 50)
	close.pressed.connect(queue_free)
	v.add_child(close)
	# al centro dello schermo, quando conosce la sua grandezza
	panel.position = size / 2.0 - Vector2(220, 100)
	panel.resized.connect(func(): panel.position = (size - panel.size) / 2.0)


# ---------------- aiuti per il disegno ----------------
func draw_text_center(pos: Vector2, text: String, font_size := 20, color := Color.WHITE) -> void:
	var font := get_theme_default_font()
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, pos + Vector2(-w / 2.0, font_size / 3.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


## Griglia quadrata centrata nell'area: restituisce [origine, lato della cella]
func grid_layout(cols: int, rows: int, rect: Rect2 = Rect2()) -> Array:
	var r := rect if rect.size != Vector2.ZERO else area
	var cell := floorf(minf(r.size.x / cols, r.size.y / rows))
	var origin := r.position + (r.size - Vector2(cols, rows) * cell) / 2.0
	return [origin, cell]
