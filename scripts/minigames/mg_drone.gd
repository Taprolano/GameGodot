extends "res://scripts/minigames/mg_base.gd"
## Foto dal drone: due foto 3D vere di un pezzo della tua città, prese con una telecamera dall'alto.
## Nella foto di destra ci sono differenze sottili: un albero o una decorazione che manca,
## il colore di una parte di un edificio, un'auto o un passante che non c'è.
## Clicca una differenza su una delle due foto (vale anche un po' intorno).
## Le foto si fanno all'inizio: per un attimo la città si ferma (auto e passanti) così le due foto
## sono identiche a parte le differenze messe apposta.
## Città più grande = più differenze da trovare.

const PHOTO_SIZE := Vector2i(960, 720)

var _photo_a: Texture2D
var _photo_b: Texture2D
var _diffs: Array = []     # {"uv": Vector2 (0-1 nella foto), "found": bool}
var _found := 0
var _misses := 0
var _end_wait := -1.0
var _ready_photos := false
var _marks: Array = []     # clic sbagliati: {"uv", "life"}


func _setup() -> void:
	time_limit = 0.0       # il tempo parte quando le foto sono pronte
	time_left = 0.0
	_take_photos()


# ---------------- le foto ----------------
func _city() -> Node3D:
	var hud := get_parent()
	if hud != null and "city" in hud:
		return hud.get("city")
	return null


func _take_photos() -> void:
	var city := _city()
	if city == null:
		finish()
		return
	# città ferma mentre si scattano le due foto
	var old_mode := city.process_mode
	city.process_mode = Node.PROCESS_MODE_DISABLED
	var helpers: Array = []
	for hname in ["_cursor", "_select_box", "_ghost", "_ghost_sign"]:
		var n = city.get(hname)
		if n is Node3D and n.visible:
			helpers.append(n)
			n.visible = false
	var sub := SubViewport.new()
	sub.size = PHOTO_SIZE
	sub.world_3d = city.get_world_3d()
	sub.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var cam := Camera3D.new()
	cam.fov = 45.0
	sub.add_child(cam)
	add_child(sub)
	cam.current = true
	cam.global_transform = _drone_pose(city)
	# prima foto
	_photo_a = await _shoot(sub)
	# differenze
	var undo: Array = []
	var picked := _apply_differences(city, cam, undo)
	_photo_b = await _shoot(sub)
	for u in undo:
		(u as Callable).call()
	for n in helpers:
		n.visible = true
	city.process_mode = old_mode
	sub.queue_free()
	_diffs = picked
	if _diffs.is_empty():
		finish()
		return
	_ready_photos = true
	time_limit = B.DRONE_DURATION
	time_left = time_limit


func _shoot(sub: SubViewport) -> Texture2D:
	sub.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := sub.get_texture().get_image()
	return ImageTexture.create_from_image(img)


## Drone sopra un edificio a caso (o sopra il centro), guardando in giù di sbieco
func _drone_pose(city: Node3D) -> Transform3D:
	var e = Game.eco
	var spots: Array = []
	for p in e.buildings:
		if e.buildings[p]["type"] != "strada":
			spots.append(p)
	var target := Vector3.ZERO
	if not spots.is_empty():
		target = city.call("cell_center", spots[rng.randi_range(0, spots.size() - 1)])
	# non troppo vicino al bordo della mappa, altrimenti nella foto si vede il vuoto
	var lim := maxf(0.0, B.GRID_SIZE / 2.0 - B.DRONE_EDGE_MARGIN)
	target.x = clampf(target.x, -lim, lim)
	target.z = clampf(target.z, -lim, lim)
	var yaw := deg_to_rad(45.0 + 90.0 * rng.randi_range(0, 3))
	var pitch := deg_to_rad(-60.0)
	var dist: float = B.DRONE_DISTANCE
	var dir := Vector3(cos(pitch) * sin(yaw), sin(pitch), cos(pitch) * cos(yaw))
	var pos := target - dir * dist
	return Transform3D(Basis.looking_at(dir, Vector3.UP), pos)


## Sceglie e applica le differenze tra gli oggetti che si vedono nella foto.
## Ogni modifica mette in "undo" la funzione che la annulla.
func _apply_differences(city: Node3D, cam: Camera3D, undo: Array) -> Array:
	var want: int = int(round(lerpf(B.DRONE_DIFFERENCES, B.DRONE_DIFFERENCES_HARD, city_level())))
	# candidati divisi per genere, poi presi a turno così le differenze sono varie
	var groups := {"deco": [], "car": [], "walker": [], "color": []}   # genere -> [{"kind", "node", "pos"}]
	for f in city.get("_fillers"):
		var box := _bounds(f)
		if box.size.y >= B.DRONE_MIN_HEIGHT:
			groups["deco"].append({"kind": "hide", "node": f, "pos": box.get_center()})
	for car in city.get("_cars"):
		groups["car"].append({"kind": "hide", "node": car["node"], "pos": _bounds(car["node"]).get_center()})
	for w in city.get("_walkers"):
		groups["walker"].append({"kind": "hide", "node": w["node"], "pos": _bounds(w["node"]).get_center()})
	var bn: Dictionary = city.get("_building_nodes")
	for p in bn:
		if Game.eco.buildings.has(p) and Game.eco.buildings[p]["type"] != "strada":
			var box := _bounds(bn[p])
			groups["color"].append({"kind": "color", "node": bn[p], "pos": box.get_center() + Vector3(0, box.size.y * 0.3, 0)})
	var cands: Array = []
	var keys: Array = groups.keys()
	for k in keys:
		groups[k].shuffle()
	keys.shuffle()
	var left := true
	while left:
		left = false
		for k in keys:
			if not groups[k].is_empty():
				cands.append(groups[k].pop_back())
				left = true
	var out: Array = []
	for c in cands:
		if out.size() >= want:
			break
		var node: Node3D = c["node"]
		if not is_instance_valid(node) or not node.is_visible_in_tree():
			continue
		var pos: Vector3 = c["pos"]
		if cam.is_position_behind(pos):
			continue
		var uv := cam.unproject_position(pos) / Vector2(PHOTO_SIZE)
		# non troppo sul bordo, e lontano dalle altre differenze
		if uv.x < 0.06 or uv.y < 0.06 or uv.x > 0.94 or uv.y > 0.94:
			continue
		var close := false
		for o in out:
			if o["uv"].distance_to(uv) < B.DRONE_HIT_RADIUS * 2.0:
				close = true
		if close:
			continue
		if c["kind"] == "hide":
			node.visible = false
			undo.append(func(): if is_instance_valid(node): node.visible = true)
		elif not _recolor(node, undo):
			continue
		out.append({"uv": uv, "found": false})
	return out


## Cambia il colore di un pezzo dell'edificio (una superficie di una mesh a caso)
func _recolor(node: Node3D, undo: Array) -> bool:
	var meshes: Array = node.find_children("*", "MeshInstance3D", true, false)
	if node is MeshInstance3D:
		meshes.append(node)
	meshes.shuffle()
	for m in meshes:
		var mi := m as MeshInstance3D
		if mi.mesh == null or mi.mesh.get_surface_count() == 0 or not mi.is_visible_in_tree():
			continue
		var s := rng.randi_range(0, mi.mesh.get_surface_count() - 1)
		var mat := mi.get_active_material(s)
		if not (mat is BaseMaterial3D):
			continue
		var copy := (mat as BaseMaterial3D).duplicate() as BaseMaterial3D
		var col := copy.albedo_color
		col.h = fposmod(col.h + rng.randf_range(0.25, 0.75), 1.0)
		col.s = maxf(col.s, 0.5)
		copy.albedo_color = col
		var old := mi.get_surface_override_material(s)
		mi.set_surface_override_material(s, copy)
		undo.append(func(): if is_instance_valid(mi): mi.set_surface_override_material(s, old))
		return true
	return false


## Scatola che contiene tutte le mesh visibili del nodo (coordinate del mondo)
func _bounds(node: Node3D) -> AABB:
	var box := AABB(node.global_position, Vector3.ZERO)
	var meshes: Array = node.find_children("*", "VisualInstance3D", true, false)
	if node is VisualInstance3D:
		meshes.append(node)
	for m in meshes:
		var vi := m as VisualInstance3D
		box = box.merge(vi.global_transform * vi.get_aabb())
	return box


# ---------------- gioco ----------------
func _photo_rects() -> Array:
	var gap := 30.0
	var w := (area.size.x - gap) / 2.0
	var h := w * PHOTO_SIZE.y / PHOTO_SIZE.x
	if h > area.size.y:
		h = area.size.y
		w = h * PHOTO_SIZE.x / PHOTO_SIZE.y
	var y := area.position.y + (area.size.y - h) / 2.0
	var x0 := area.get_center().x - w - gap / 2.0
	return [Rect2(x0, y, w, h), Rect2(x0 + w + gap, y, w, h)]


func _on_press(pos: Vector2) -> void:
	if not _ready_photos or _end_wait >= 0.0:
		return
	for r in _photo_rects():
		if not r.has_point(pos):
			continue
		var uv: Vector2 = (pos - r.position) / r.size
		var best := -1
		var best_d: float = B.DRONE_HIT_RADIUS
		for i in _diffs.size():
			var d: float = _diffs[i]["uv"].distance_to(uv)
			if not _diffs[i]["found"] and d < best_d:
				best = i
				best_d = d
		if best >= 0:
			_diffs[best]["found"] = true
			_found += 1
			if _found == _diffs.size():
				_end_wait = 0.0
		else:
			_misses += 1
			_marks.append({"uv": uv, "life": 0.6})
		return


func _update(delta: float) -> void:
	for m in _marks.duplicate():
		m["life"] -= delta
		if m["life"] <= 0.0:
			_marks.erase(m)
	if _end_wait >= 0.0:
		_end_wait += delta
		if _end_wait > 1.0:
			finish()


func _draw_game() -> void:
	if not _ready_photos:
		draw_text_center(area.get_center(), tr("Il drone sta scattando le foto..."), 32)
		return
	var rects := _photo_rects()
	var photos := [_photo_a, _photo_b]
	for i in 2:
		var r: Rect2 = rects[i]
		draw_rect(r.grow(6), Ui.PANEL)
		draw_texture_rect(photos[i], r, false)
		draw_rect(r.grow(6), Ui.PANEL_BORDER, false, 3.0)
		var rad := r.size.x * B.DRONE_HIT_RADIUS
		for d in _diffs:
			if d["found"]:
				draw_arc(r.position + d["uv"] * r.size, rad, 0, TAU, 32, Ui.HIGHLIGHT, 5.0)
				draw_arc(r.position + d["uv"] * r.size, rad + 3, 0, TAU, 32, Ui.TEXT, 2.0)
		for m in _marks:
			var c: Vector2 = r.position + m["uv"] * r.size
			var col := Color(Ui.NEG_FILL, clampf(m["life"] / 0.6, 0.0, 1.0))
			draw_line(c - Vector2(14, 14), c + Vector2(14, 14), col, 5.0)
			draw_line(c - Vector2(14, -14), c + Vector2(14, -14), col, 5.0)


func _status_text() -> String:
	return tr("Differenze trovate %d/%d") % [_found, _diffs.size()]


func _result() -> float:
	return float(_found) / maxf(1.0, _diffs.size())


func _result_text() -> String:
	return tr("Differenze trovate: %d su %d") % [_found, _diffs.size()]
