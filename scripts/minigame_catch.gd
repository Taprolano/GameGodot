extends Control
## Minigioco di prova: "Raccolta veloce".
## Dai camion cadono pacchi: cliccali (o toccali) prima che tocchino terra.
## Il premio dipende da quanti ne prendi: anche una partita mediocre dà qualcosa.
## Funziona con mouse e tocco; il clic vale anche un po' fuori dal pacco (MINIGAME_HIT_MARGIN).

const B = preload("res://scripts/balance.gd")

var _time_left := B.MINIGAME_DURATION
var _spawn_timer := 0.0
var _score := 0
var _missed := 0
var _running := true
var _area: Control
var _status: Label
var _packages: Array[ColorRect] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	# Il minigioco entra nella scena prima di questa riga: con set_anchors_preset
	# Godot manterrebbe la grandezza attuale (zero) e la schermata resterebbe invisibile.
	# set_anchors_and_offsets_preset invece la allarga a tutto lo schermo.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_rng.randomize()

	var bg := ColorRect.new()
	bg.color = Color(0.1, 0.12, 0.18, 0.92)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	# zona di gioco
	_area = Control.new()
	_area.set_anchors_preset(Control.PRESET_FULL_RECT)
	_area.offset_top = 80
	_area.offset_bottom = -40
	_area.offset_left = 200
	_area.offset_right = -200
	_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_area)

	var ground := ColorRect.new()
	ground.color = Color(0.4, 0.35, 0.3)
	ground.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	ground.offset_top = -8
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_area.add_child(ground)

	_status = Label.new()
	_status.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_status.offset_top = 15
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.add_theme_font_size_override("font_size", 26)
	add_child(_status)


func _process(delta: float) -> void:
	if not _running:
		return
	_time_left -= delta
	_spawn_timer -= delta
	# il ritmo accelera un po' verso la fine
	if _spawn_timer <= 0.0:
		var progress := 1.0 - _time_left / B.MINIGAME_DURATION
		_spawn_timer = B.MINIGAME_SPAWN_EVERY * (1.0 - 0.4 * progress)
		_spawn_package()

	var floor_y := _area.size.y - 8.0
	for p in _packages.duplicate():
		var speed: float = p.get_meta("speed")
		p.position.y += speed * delta
		if p.position.y + p.size.y >= floor_y:
			_missed += 1
			_remove(p)

	_status.text = "Raccolta veloce  -  Tempo %d  -  Presi %d  -  Persi %d" % [ceili(maxf(_time_left, 0.0)), _score, _missed]
	if _time_left <= 0.0:
		_finish()


func _spawn_package() -> void:
	# il pacco è solo un disegno: i clic li controlla _gui_input con un margine in più
	var p := ColorRect.new()
	p.size = Vector2(80, 60)
	p.color = Color.from_hsv(_rng.randf_range(0.05, 0.12), 0.65, 0.85)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.position = Vector2(_rng.randf_range(0.0, maxf(_area.size.x - 80.0, 0.0)), -60.0)
	p.set_meta("speed", B.MINIGAME_FALL_SPEED * _rng.randf_range(0.8, 1.4))
	var tape := ColorRect.new()
	tape.color = Color(0.95, 0.85, 0.6)
	tape.position = Vector2(34, 0)
	tape.size = Vector2(12, 60)
	tape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(tape)
	_area.add_child(p)
	_packages.append(p)


func _gui_input(event: InputEvent) -> void:
	# clic del mouse o tocco sullo schermo (Godot trasforma il tocco in clic)
	if not _running or not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	# prende il pacco più vicino al punto cliccato, contando un margine intorno
	var best: ColorRect = null
	var best_d := INF
	for p in _packages:
		var r := Rect2(p.global_position, p.size).grow(B.MINIGAME_HIT_MARGIN)
		if r.has_point(mb.global_position):
			var d := (p.global_position + p.size / 2.0).distance_to(mb.global_position)
			if d < best_d:
				best_d = d
				best = p
	if best != null:
		_score += 1
		_remove(best)
	accept_event()


func _remove(p: ColorRect) -> void:
	_packages.erase(p)
	p.queue_free()


func _finish() -> void:
	_running = false
	for p in _packages.duplicate():
		_remove(p)
	var result: String = Game.finish_minigame(_score)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(panel)
	var v := VBoxContainer.new()
	panel.add_child(v)
	var l := Label.new()
	l.text = result
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 24)
	v.add_child(l)
	var close := Button.new()
	close.text = "Torna alla città"
	close.pressed.connect(queue_free)
	v.add_child(close)
