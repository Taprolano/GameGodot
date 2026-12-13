extends Node
## Miniature dei modelli 3D veri per i pulsanti della barra di costruzione.
## Ogni edificio viene fotografato una volta in un piccolo mondo 3D a parte
## (SubViewport con fondo trasparente); il pulsante mostra quella foto.
## Se il modello manca, get_texture() restituisce null e il pulsante tiene l'icona.

const Models = preload("res://scripts/models.gd")

const SIZE := Vector2i(208, 120)   # 2x della misura sul pulsante, per avere bordi puliti
const VIEW_DIR := Vector3(0.62, 0.55, 0.78)   # da davanti (+Z) un po' di lato, dall'alto

var _views := {}


func get_texture(type: String) -> Texture2D:
	if _views.has(type):
		return (_views[type] as SubViewport).get_texture()
	var model := _model(type)
	if model == null:
		return null
	var sv := SubViewport.new()
	sv.size = SIZE
	sv.own_world_3d = true
	sv.transparent_bg = true
	sv.msaa_3d = Viewport.MSAA_4X
	sv.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(sv)

	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.82, 0.88, 0.98)
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	sv.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -30, 0)   # come il sole della città
	sun.light_energy = 1.1
	sv.add_child(sun)

	sv.add_child(model)
	var box := Models._aabb(model, Transform3D.IDENTITY)
	var center := box.get_center()
	var basis := Basis.looking_at(-VIEW_DIR.normalized())
	# ingombro del modello visto dalla telecamera
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for i in 8:
		var p: Vector3 = basis.inverse() * (box.get_endpoint(i) - center)
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y))
	var w := hi.x - lo.x
	var h := hi.y - lo.y
	var aspect := float(SIZE.x) / SIZE.y
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = maxf(h, w / aspect) * 1.12
	var mid := (lo + hi) / 2.0
	cam.transform = Transform3D(basis, center + basis * Vector3(mid.x, mid.y, 0) + VIEW_DIR.normalized() * 20.0)
	cam.near = 0.1
	cam.far = 60.0
	sv.add_child(cam)
	cam.current = true
	_views[type] = sv
	return sv.get_texture()


func _model(type: String) -> Node3D:
	if type == "strada":
		var r := Models.road(["E", "W", "N", "S"])
		if r == null:
			return null
		var root := Node3D.new()
		root.add_child(r)
		return root
	return Models.building(type, 1, Vector2i(2, 3), 0)
