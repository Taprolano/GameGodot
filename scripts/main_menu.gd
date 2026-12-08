extends Node3D
## Menu principale: dietro c'è uno skyline fatto con i modellini della città
## (strada con auto che passano, palazzi e grattacieli), con la telecamera che si muove piano.
## Voci: Continua, Nuova partita, Opzioni, Esci.

const Models = preload("res://scripts/models.gd")

## Titolo provvisorio del gioco: si cambia qui (e in project.godot, config/name)
const GAME_TITLE := "Incremetropolis"

const ROAD_HALF := 14          # la strada va da -14 a +14 lungo X
const CAR_COUNT := 10
const CAR_SPEED := 1.6         # lotti al secondo

var _env: Environment
var _sun: DirectionalLight3D
var _camera: Camera3D
var _time := 0.0
var _cars: Array = []          # {"node", "dir"}
var _rng := RandomNumberGenerator.new()
var _ui: Control
var _layer: CanvasLayer
var _options_open := false


func _ready() -> void:
	_rng.seed = 7
	_make_world()
	_make_skyline()
	_build_ui()


# ---------------------------------------------------------------- mondo 3D
func _make_world() -> void:
	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.3, 0.5, 0.9)
	sky_mat.sky_horizon_color = Color(0.95, 0.8, 0.7)
	sky_mat.ground_horizon_color = Color(0.95, 0.8, 0.7)
	sky.sky_material = sky_mat
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)

	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-30, -50, 0)   # sole basso, da tramonto
	_sun.light_energy = 1.1
	_sun.light_color = Color(1.0, 0.92, 0.8)
	add_child(_sun)
	Settings.apply_3d(_env, _sun)

	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(80, 80)
	ground.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.45, 0.7, 0.4)
	ground.material_override = mat
	ground.position.y = -0.01
	add_child(ground)

	_camera = Camera3D.new()
	_camera.fov = 45
	add_child(_camera)
	_place_camera()


func _make_skyline() -> void:
	# strada dritta lungo X (il pezzo "road-straight" è già aperto a est e ovest)
	for x in range(-ROAD_HALF, ROAD_HALF + 1):
		var r := Models.road(["E", "W"])
		if r != null:
			r.position = Vector3(x, 0, 0)
			add_child(r)
		if x % 4 == 0:
			var light := Models.street_light()
			if light != null:
				light.position = Vector3(x, 0, 0.45)
				add_child(light)
	# file di edifici dietro la strada: negozi davanti, poi grattacieli sempre più grandi
	for row in 4:
		for x in range(-ROAD_HALF, ROAD_HALF + 1):
			var pos := Vector2i(x, row)
			var b: Node3D
			if row == 0:
				b = Models.building("negozio", 1, pos, 0)
			else:
				b = Models.building("negozio", 1, pos, 2 + row)   # più "traguardi" = palazzo più grande
			if b == null:
				b = _box_building(row)
			b.position = Vector3(x, 0, -1.0 - row * 1.05)
			add_child(b)
	# qualche albero davanti alla strada
	for x in range(-ROAD_HALF, ROAD_HALF + 1, 3):
		var t := Models.small_tree()
		if t != null:
			t.position = Vector3(x + 0.5, 0, 1.0)
			add_child(t)
	# auto sulle due corsie
	for i in CAR_COUNT:
		var dir := 1.0 if i % 2 == 0 else -1.0
		var car := Models.car(_rng, 0.4)
		if car == null:
			car = _box_car()
		car.position = Vector3(_rng.randf_range(-ROAD_HALF, ROAD_HALF), 0.02, 0.18 * dir)
		car.rotation.y = PI / 2.0 if dir > 0.0 else -PI / 2.0   # davanti del modello = +Z
		add_child(car)
		_cars.append({"node": car, "dir": dir, "speed": CAR_SPEED * _rng.randf_range(0.8, 1.2)})


func _box_building(row: int) -> Node3D:
	var m := MeshInstance3D.new()
	var box := BoxMesh.new()
	var h := 0.8 + row * 0.9 + _rng.randf() * 0.8
	box.size = Vector3(0.8, h, 0.8)
	m.mesh = box
	m.position.y = h / 2.0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.from_hsv(_rng.randf(), 0.4, 0.9)
	m.material_override = mat
	var root := Node3D.new()
	root.add_child(m)
	return root


func _box_car() -> Node3D:
	var m := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.2, 0.12, 0.36)
	m.mesh = box
	m.position.y = 0.06
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.from_hsv(_rng.randf(), 0.7, 0.95)
	m.material_override = mat
	var root := Node3D.new()
	root.add_child(m)
	return root


func _process(delta: float) -> void:
	_time += delta
	_place_camera()
	for c in _cars:
		var n: Node3D = c["node"]
		n.position.x += c["dir"] * c["speed"] * delta
		if n.position.x > ROAD_HALF:
			n.position.x = -ROAD_HALF
		elif n.position.x < -ROAD_HALF:
			n.position.x = ROAD_HALF


## La telecamera scivola piano a destra e sinistra guardando lo skyline
func _place_camera() -> void:
	var a := sin(_time * 0.08) * 0.35
	_camera.position = Vector3(sin(a) * 9.0, 2.2, cos(a) * 9.0 + 1.0)
	_camera.look_at(Vector3(sin(a) * 2.0, 1.6, -2.0))


# ---------------------------------------------------------------- interfaccia
func _build_ui() -> void:
	if _layer != null:
		_layer.queue_free()
	_layer = CanvasLayer.new()
	add_child(_layer)
	_ui = Control.new()
	_layer.add_child(_ui)
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := PanelContainer.new()
	_ui.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	panel.position = Vector2(80, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)

	var title := Label.new()
	title.text = GAME_TITLE
	title.add_theme_font_size_override("font_size", 56)
	v.add_child(title)
	v.add_child(HSeparator.new())

	if _options_open:
		_build_options(v)
	else:
		_build_main(v)
	# centra in verticale dopo che il pannello ha preso la sua misura
	panel.resized.connect(func(): panel.position.y = (get_viewport().get_visible_rect().size.y - panel.size.y) / 2.0)


func _button(parent: Control, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(340, 56)
	b.add_theme_font_size_override("font_size", 24)
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func _build_main(v: VBoxContainer) -> void:
	var has_save := FileAccess.file_exists(Game.SAVE_PATH)
	if has_save:
		_button(v, tr("Continua"), _continue)
	_button(v, tr("Nuova partita"), _new_game_ask if has_save else _new_game)
	_button(v, tr("Opzioni"), func():
		_options_open = true
		_build_ui())
	_button(v, tr("Esci"), func():
		Game.save_game()
		get_tree().quit())


func _build_options(v: VBoxContainer) -> void:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 12)
	v.add_child(grid)

	var l1 := Label.new()
	l1.text = tr("Lingua")
	grid.add_child(l1)
	var lang := OptionButton.new()
	var codes := Settings.LANGUAGES.keys()
	for c in codes:
		lang.add_item(Settings.LANGUAGES[c])
	lang.selected = codes.find(Settings.language)
	lang.item_selected.connect(func(i: int):
		Settings.language = codes[i]
		Settings.apply()
		Settings.save()
		Game.eco.recompute()   # le note degli edifici vengono riscritte nella nuova lingua
		_build_ui())   # ridisegna il menu nella nuova lingua
	grid.add_child(lang)

	var l2 := Label.new()
	l2.text = tr("Schermo intero")
	grid.add_child(l2)
	var fs := CheckButton.new()
	fs.button_pressed = Settings.fullscreen
	fs.toggled.connect(func(on: bool):
		Settings.fullscreen = on
		Settings.apply()
		Settings.save())
	grid.add_child(fs)

	var l3 := Label.new()
	l3.text = tr("Qualità grafica")
	grid.add_child(l3)
	var q := OptionButton.new()
	for n in Settings.QUALITY_NAMES:
		q.add_item(tr(n))
	q.selected = Settings.quality
	q.item_selected.connect(func(i: int):
		Settings.quality = i
		Settings.apply()
		Settings.apply_3d(_env, _sun)
		Settings.save())
	grid.add_child(q)

	_button(v, tr("Indietro"), func():
		_options_open = false
		_build_ui())


func _continue() -> void:
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _new_game_ask() -> void:
	var dlg := ConfirmationDialog.new()
	dlg.title = tr("Nuova partita")
	dlg.dialog_text = tr("La partita salvata verrà cancellata, compreso il prestige. Vuoi continuare?")
	dlg.ok_button_text = tr("Sì, ricomincia")
	dlg.cancel_button_text = tr("No")
	dlg.confirmed.connect(_new_game)
	_ui.add_child(dlg)
	dlg.popup_centered()


func _new_game() -> void:
	Game.reset_game()
	get_tree().change_scene_to_file("res://scenes/main.tscn")
