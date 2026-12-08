extends Node3D
## Disegna la città in 3D con forme semplici (segnaposto al posto dei modelli veri)
## e gestisce i clic sulla mappa: costruire, selezionare, spostare.

signal cell_clicked(pos: Vector2i)

const B = preload("res://scripts/balance.gd")

enum Mode { SELECT, BUILD, MOVE }

var camera: Camera3D
var mode := Mode.SELECT
var build_type := ""
var selected := Vector2i(-1, -1)

var _tiles := {}                # Vector2i -> MeshInstance3D del terreno
var _building_nodes := {}       # Vector2i -> Node3D
var _ghost: MeshInstance3D      # anteprima dell'edificio sotto il mouse
var _cursor: MeshInstance3D     # riquadro sul lotto sotto il mouse
var _select_box: MeshInstance3D # riquadro sul lotto selezionato
var _hover := Vector2i(-1, -1)
var _mat_cache := {}


func _ready() -> void:
	_build_ground()
	_cursor = _make_frame(Color(1, 1, 1, 0.8))
	_select_box = _make_frame(Color(1, 0.9, 0.2, 1))
	_select_box.visible = false
	_ghost = MeshInstance3D.new()
	_ghost.mesh = BoxMesh.new()
	_ghost.visible = false
	add_child(_ghost)
	Game.city_changed.connect(refresh)
	refresh()


# ---------------------------------------------------------------- coordinate
static func cell_center(pos: Vector2i) -> Vector3:
	var half := B.GRID_SIZE / 2.0
	return Vector3(pos.x - half + 0.5, 0.0, pos.y - half + 0.5)


func _mouse_cell(screen_pos: Vector2) -> Vector2i:
	if camera == null:
		return Vector2i(-1, -1)
	var origin := camera.project_ray_origin(screen_pos)
	var dir := camera.project_ray_normal(screen_pos)
	var hit = Plane(Vector3.UP, 0.0).intersects_ray(origin, dir)
	if hit == null:
		return Vector2i(-1, -1)
	var p: Vector3 = hit
	var half := B.GRID_SIZE / 2.0
	return Vector2i(floori(p.x + half), floori(p.z + half))


# ---------------------------------------------------------------- input
func _unhandled_input(event: InputEvent) -> void:
	if Game.minigame_active:
		return
	if event is InputEventMouseMotion:
		_hover = _mouse_cell((event as InputEventMouseMotion).position)
		_update_cursor()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var cell := _mouse_cell(mb.position)
			if Game.eco.in_grid(cell):
				_on_click(cell)
	elif event is InputEventKey and event.pressed and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
		set_mode(Mode.SELECT)


func _on_click(cell: Vector2i) -> void:
	match mode:
		Mode.BUILD:
			if Game.build(build_type, cell):
				# resta in modalità costruzione per piazzarne altri
				_update_cursor()
		Mode.MOVE:
			if Game.move(selected, cell):
				selected = cell
				set_mode(Mode.SELECT)
		Mode.SELECT:
			selected = cell
			_update_selection()
			cell_clicked.emit(cell)


func set_mode(m: Mode, type: String = "") -> void:
	mode = m
	build_type = type
	_update_cursor()
	_update_selection()
	cell_clicked.emit(selected)


# ---------------------------------------------------------------- disegno
func _material(color: Color, transparent := false) -> StandardMaterial3D:
	var key := str(color) + str(transparent)
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.8
	if transparent:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_cache[key] = m
	return m


func _build_ground() -> void:
	var tile_mesh := BoxMesh.new()
	tile_mesh.size = Vector3(0.96, 0.1, 0.96)
	for x in B.GRID_SIZE:
		for y in B.GRID_SIZE:
			var t := MeshInstance3D.new()
			t.mesh = tile_mesh
			t.position = cell_center(Vector2i(x, y)) + Vector3(0, -0.05, 0)
			add_child(t)
			_tiles[Vector2i(x, y)] = t
	# base sotto la griglia
	var base := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(B.GRID_SIZE + 1, 0.3, B.GRID_SIZE + 1)
	base.mesh = bm
	base.position = Vector3(0, -0.26, 0)
	base.material_override = _material(Color(0.35, 0.32, 0.28))
	add_child(base)


func _make_frame(color: Color) -> MeshInstance3D:
	var f := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = Vector3(1.0, 0.04, 1.0)
	f.mesh = m
	f.material_override = _material(Color(color.r, color.g, color.b, 0.35), true)
	add_child(f)
	return f


func refresh() -> void:
	# terreno: verde se il quartiere è tuo, grigio se da comprare
	for pos in _tiles:
		var owned: bool = Game.eco.cell_unlocked(pos)
		var checker := 0.03 if (pos.x + pos.y) % 2 == 0 else 0.0
		var col := Color(0.50 + checker, 0.72 + checker, 0.40) if owned else Color(0.55 + checker, 0.55 + checker, 0.55)
		_tiles[pos].material_override = _material(col)

	# edifici: rifà tutto (va bene per un prototipo con poche centinaia di lotti)
	for pos in _building_nodes:
		_building_nodes[pos].queue_free()
	_building_nodes = {}
	for pos in Game.eco.buildings:
		var b: Dictionary = Game.eco.buildings[pos]
		var node := _make_building(b["type"], b["level"])
		node.position = cell_center(pos)
		add_child(node)
		_building_nodes[pos] = node
	_update_selection()


func _make_building(type: String, level: int) -> Node3D:
	var d: Dictionary = B.BUILDINGS[type]
	var root := Node3D.new()
	# altezza cresce un po' con il livello; ai traguardi (10, 25, ...) si nota il salto
	var milestones := 0
	for ms in B.MILESTONES:
		if level >= ms:
			milestones += 1
	var h: float = d["height"] * (1.0 + 0.04 * minf(level - 1, 20)) * (1.0 + 0.35 * milestones)
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	if type == "parco":
		bm.size = Vector3(0.9, h, 0.9)
	else:
		bm.size = Vector3(0.7, h, 0.7)
	body.mesh = bm
	body.position.y = h / 2.0
	body.material_override = _material(d["color"])
	root.add_child(body)
	# tetto più scuro, per leggere meglio la forma dall'alto
	if type != "parco":
		var roof := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(0.76, 0.08, 0.76)
		roof.mesh = rm
		roof.position.y = h + 0.04
		roof.material_override = _material((d["color"] as Color).darkened(0.35))
		root.add_child(roof)
	else:
		# qualche "albero" segnaposto
		for i in 3:
			var tree := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.12
			sm.height = 0.24
			tree.mesh = sm
			tree.position = Vector3(-0.25 + i * 0.25, h + 0.12, 0.2 - (i % 2) * 0.35)
			tree.material_override = _material(Color(0.15, 0.55, 0.2))
			root.add_child(tree)
	return root


func _update_cursor() -> void:
	var vis: bool = Game.eco.in_grid(_hover)
	_cursor.visible = vis
	_ghost.visible = false
	if not vis:
		return
	_cursor.position = cell_center(_hover) + Vector3(0, 0.02, 0)
	if mode == Mode.BUILD and build_type != "":
		var ok: bool = Game.eco.can_build(build_type, _hover) == ""
		var d: Dictionary = B.BUILDINGS[build_type]
		(_ghost.mesh as BoxMesh).size = Vector3(0.7, d["height"], 0.7)
		_ghost.position = cell_center(_hover) + Vector3(0, d["height"] / 2.0, 0)
		var c: Color = d["color"] if ok else Color(1, 0.2, 0.2)
		_ghost.material_override = _material(Color(c.r, c.g, c.b, 0.5), true)
		_ghost.visible = true
	elif mode == Mode.MOVE:
		var ok: bool = Game.eco.cell_unlocked(_hover) and not Game.eco.buildings.has(_hover)
		_cursor.material_override = _material(Color(0.3, 1, 0.3, 0.35) if ok else Color(1, 0.3, 0.3, 0.35), true)
		return
	_cursor.material_override = _material(Color(1, 1, 1, 0.35), true)


func _update_selection() -> void:
	var vis: bool = mode != Mode.BUILD and Game.eco.in_grid(selected)
	_select_box.visible = vis
	if vis:
		_select_box.position = cell_center(selected) + Vector3(0, 0.03, 0)
