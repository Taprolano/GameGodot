extends Node3D
## Menu principale: dietro c'è uno skyline fatto con i modellini della città
## (strada con auto che passano, palazzi e grattacieli), con la telecamera che si muove piano.
## Voci: Continua, Nuova partita, Opzioni, Esci.

const Models = preload("res://scripts/models.gd")

## Titolo provvisorio del gioco: si cambia qui (e in project.godot, config/name)
const GAME_TITLE := "Incremetropolis"

const ROAD_HALF := 14          # la strada va da -14 a +14 lungo X
const CAR_COUNT := 10
const SECOND_ROAD_Z := 3       # seconda strada davanti, con le villette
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
	ground.material_override = Models.grass_material(Color(0.45, 0.7, 0.4), 0.6)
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
	_make_foreground()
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


## Davanti alla strada principale: giardini sul retro, una fila di villette che guardano
## una seconda strada, poi un parco con boschetti a macchie fino alla telecamera.
func _make_foreground() -> void:
	var woods := FastNoiseLite.new()
	woods.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	woods.seed = 3
	woods.frequency = 0.22
	# seconda strada, parallela alla prima
	for x in range(-ROAD_HALF, ROAD_HALF + 1):
		var r := Models.road(["E", "W"])
		if r != null:
			r.position = Vector3(x, 0, SECOND_ROAD_Z)
			add_child(r)
		if x % 4 == 2:
			var light := Models.street_light()
			if light != null:
				light.position = Vector3(x, 0, SECOND_ROAD_Z - 0.45)
				add_child(light)
	for x in range(-ROAD_HALF, ROAD_HALF + 1):
		var h := absi(x * 92821) % 100
		# villette (il davanti dei modelli guarda +Z, cioè verso la seconda strada), con qualche buco
		if h % 5 != 0:
			var house := Models.building("casa", 1, Vector2i(x, 11), 0)
			if house != null:
				house.position = Vector3(x, 0, SECOND_ROAD_Z - 1.0)
				add_child(house)
		# giardini sul retro, tra la strada principale e le villette
		var n := (woods.get_noise_2d(x, 1) + 1.0) / 2.0
		if n > 0.45:
			var back := Models.tree_cluster(h * 31 + 1, clampi(1 + int((n - 0.45) * 10.0), 1, 4))
			back.position = Vector3(x, 0, 1.0)
			add_child(back)
		# parco davanti: macchie di alberi, più rade man mano che ci si avvicina
		for z in range(SECOND_ROAD_Z + 1, SECOND_ROAD_Z + 6):
			var nz := (woods.get_noise_2d(x, z) + 1.0) / 2.0
			var limit := 0.5 + (z - SECOND_ROAD_Z) * 0.04
			if nz < limit:
				continue
			var c := Models.tree_cluster(h * 131 + z * 17, clampi(1 + int((nz - limit) * 12.0), 1, 5))
			c.position = Vector3(x, 0, z)
			add_child(c)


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
# Disposizione e stile dai mockup "Menu principale", "Opzioni" e "conferma" del canvas di design.
func _build_ui() -> void:
	if _layer != null:
		_layer.queue_free()
	_layer = CanvasLayer.new()
	add_child(_layer)
	_ui = Control.new()
	_layer.add_child(_ui)
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _options_open:
		_build_options()
	else:
		_build_main()


## Logo: scritta Fredoka 700 da 104 px, color crema con contorno scuro e ombra blu sotto
func _logo() -> Label:
	var title := Label.new()
	title.text = GAME_TITLE
	title.theme_type_variation = "LogoLabel"
	title.add_theme_color_override("font_color", Ui.PANEL)
	title.add_theme_color_override("font_outline_color", Ui.TEXT)
	title.add_theme_constant_override("outline_size", 14)
	title.add_theme_color_override("font_shadow_color", Ui.PRIMARY)
	title.add_theme_constant_override("shadow_offset_x", 0)
	title.add_theme_constant_override("shadow_offset_y", 10)
	title.add_theme_constant_override("shadow_outline_size", 16)
	return title


func _button(parent: Control, text: String, action: Callable, type := "", icon_name := "") -> Button:
	var b := Ui.button(text, type, icon_name, 64, 24)
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func _build_main() -> void:
	var logo := _logo()
	logo.position = Vector2(108, 96)
	_ui.add_child(logo)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Ui.panel_style(Ui.R_PANEL, Ui.PANEL, Vector4(20, 20, 20, 20)))
	panel.position = Vector2(112, 320)
	panel.custom_minimum_size = Vector2(420, 0)
	_ui.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	panel.add_child(v)

	var has_save := FileAccess.file_exists(Game.SAVE_PATH)
	if has_save:
		_button(v, tr("Continua"), _continue, "PrimaryButton")
	_button(v, tr("Nuova partita"), _new_game_ask if has_save else _new_game, "" if has_save else "PrimaryButton")
	_button(v, tr("Opzioni"), func():
		_options_open = true
		_build_ui(), "", "settings")
	_button(v, tr("Esci"), func():
		Game.save_game()
		get_tree().quit())


func _build_options() -> void:
	var bg := ColorRect.new()
	bg.color = Ui.BACKDROP
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Ui.panel_style(Ui.R_PANEL, Ui.PANEL, Vector4(40, 36, 40, 36)))
	panel.custom_minimum_size = Vector2(660, 0)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)
	v.add_child(Ui.icon_row("settings", tr("Opzioni"), "TitleLabel", 40, 16))

	var codes := Settings.LANGUAGES.keys()
	var lang := OptionButton.new()
	for c in codes:
		lang.add_item(Settings.LANGUAGES[c])
	lang.selected = codes.find(Settings.language)
	lang.item_selected.connect(func(i: int):
		Settings.language = codes[i]
		Settings.apply()
		Settings.save()
		Game.eco.recompute()   # le note degli edifici vengono riscritte nella nuova lingua
		_build_ui())   # ridisegna il menu nella nuova lingua
	_option_row(v, tr("Lingua"), lang)

	var fs := CheckButton.new()
	fs.button_pressed = Settings.fullscreen
	fs.toggled.connect(func(on: bool):
		Settings.fullscreen = on
		Settings.apply()
		Settings.save())
	_option_row(v, tr("Schermo intero"), fs)

	var q := OptionButton.new()
	for n in Settings.QUALITY_NAMES:
		q.add_item(tr(n))
	q.selected = Settings.quality
	q.item_selected.connect(func(i: int):
		Settings.quality = i
		Settings.apply()
		Settings.apply_3d(_env, _sun)
		Settings.save())
	_option_row(v, tr("Qualità grafica"), q)

	# cancella tutto il salvataggio: città, prestige, traguardi, record e tutorial
	var reset := Ui.button(tr("Azzera"), "NegativeButton", "", 52)
	reset.custom_minimum_size.x = 260
	reset.disabled = not FileAccess.file_exists(Game.SAVE_PATH)
	reset.pressed.connect(_reset_ask)
	_option_row(v, tr("Azzera progressi"), reset)

	var back := Ui.button(tr("Indietro"), "", "", 64)
	back.custom_minimum_size.x = 220
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.pressed.connect(func():
		_options_open = false
		_build_ui())
	v.add_child(back)


## Riga delle opzioni: nome a sinistra, controllo a destra, linea sotto
func _option_row(v: VBoxContainer, text: String, control: Control) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 56
	v.add_child(row)
	var l := Ui.label(text, "SubtitleLabel")
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(l)
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if control is OptionButton:
		control.custom_minimum_size = Vector2(260, 52)
	row.add_child(control)
	v.add_child(HSeparator.new())


func _continue() -> void:
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _new_game_ask() -> void:
	Ui.confirm(_ui, tr("Nuova partita"), tr("La partita salvata verrà cancellata, compreso il prestige. Vuoi continuare?"),
		tr("Sì, ricomincia"), tr("No"), _new_game)


func _reset_ask() -> void:
	Ui.confirm(_ui, tr("Azzera progressi"), tr("Verranno cancellati la città, il prestige, i traguardi, i record dei minigiochi e il tutorial. Non si può annullare. Vuoi continuare?"),
		tr("Sì, azzera tutto"), tr("No"), _reset_all)


func _reset_all() -> void:
	Game.tutorial_step = 0
	Game.reset_game()
	if FileAccess.file_exists(Game.SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.SAVE_PATH))
	_options_open = false
	_build_ui()


func _new_game() -> void:
	Game.reset_game()
	get_tree().change_scene_to_file("res://scenes/main.tscn")
