extends Node3D
## Scena principale: crea luce, cielo, telecamera, città e interfaccia.
## Tutto è creato da codice per tenere il prototipo leggibile in un solo posto.

const CameraRig = preload("res://scripts/camera_rig.gd")
const CityView = preload("res://scripts/city_view.gd")
const Hud = preload("res://scripts/hud.gd")
const DayNight = preload("res://scripts/day_night.gd")


var _env: Environment
var _sun: DirectionalLight3D


func _ready() -> void:
	# cielo e luce ambientale
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.35, 0.6, 0.95)
	sky_mat.sky_horizon_color = Color(0.75, 0.85, 0.95)
	sky_mat.ground_horizon_color = Color(0.75, 0.85, 0.95)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# sole con ombre
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -30, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	add_child(sun)
	Settings.apply_3d(env, sun)
	_env = env
	_sun = sun
	Settings.changed.connect(_on_settings_changed)

	var rig := CameraRig.new()
	add_child(rig)

	var city := CityView.new()
	city.camera = rig.camera
	city.env = env
	city.sun = sun
	add_child(city)

	# ciclo giorno/notte (dopo la città, che decide i colori di giorno)
	var dn := DayNight.new()
	dn.env = env
	dn.sun = sun
	add_child(dn)

	var hud := Hud.new()
	hud.city = city
	add_child(hud)


func _on_settings_changed() -> void:
	Settings.apply_3d(_env, _sun)


func _exit_tree() -> void:
	Settings.changed.disconnect(_on_settings_changed)
