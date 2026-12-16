extends Node3D
## Disegna la città in 3D con forme semplici (segnaposto al posto dei modelli veri)
## e gestisce i clic sulla mappa: costruire, selezionare, spostare, togliere strade ed edifici.
## Mostra anche: stima verde/rossa dei lotti mentre costruisci, viste a colori, macchine.

signal cell_clicked(pos: Vector2i)
signal hover_changed
signal overlay_changed

const B = preload("res://scripts/balance.gd")
const Economy = preload("res://scripts/economy.gd")
const Models = preload("res://scripts/models.gd")

enum Mode { SELECT, BUILD, MOVE, BULLDOZE }
enum Overlay { NONE, HAPPINESS, ENERGY, ROADS }
const OVERLAY_NAMES := ["normale", "felicità", "energia", "collegamenti"]

const HEAT_PER_FRAME := 6       # lotti stimati per fotogramma (la stima richiede un ricalcolo)

var camera: Camera3D
var mode := Mode.SELECT
var overlay := Overlay.NONE
var build_type := ""
var selected := Vector2i(-1, -1)
var hover := Vector2i(-1, -1)
var hover_preview := {}         # {"value": float, "notes": Array} per il lotto sotto il mouse

var ground_tint := Color(0, 0, 0, 0)   # tinta del terreno data dalle specializzazioni
var env: Environment             # cielo e luce (li passa main.gd): cambiano con le specializzazioni
var sun: DirectionalLight3D
var _fillers: Array = []          # decorazioni sui lotti vuoti
var _tiles := {}                # Vector2i -> MeshInstance3D del terreno
var _building_nodes := {}       # Vector2i -> Node3D
var _ghost: MeshInstance3D      # anteprima dell'edificio sotto il mouse
var _ghost_label: Label3D       # testo della stima, sopra il cartellino
var _ghost_sign: Node3D         # cartellino della stima (modello signs/estimate)
var _ghost_label_back: Label3D
var _markers: Array = []        # "!" degli edifici senza strada (girano e saltellano)
var _cursor: MeshInstance3D
var _select_box: MeshInstance3D
var _mat_cache := {}
var _painting := false
var _last_paint := Vector2i(-1, -1)
var _bulldoze_roads := true   # ruspa: trascinando toglie solo il genere del primo lotto (strade o edifici)
var _heat_queue: Array = []
var _heat_values := {}          # Vector2i -> valore stimato
var _cars: Array = []           # {"node", "from", "to", "t"}
var _car_root: Node3D
var _walkers: Array = []        # {"node", "from", "to", "t", "side", "phase"}
var _walker_root: Node3D
var _rng := RandomNumberGenerator.new()
var _time := 0.0                # secondi passati (per i semafori)
const LIGHT_CYCLE := 8.0        # semaforo: metà verde per le strade est-ovest, metà per nord-sud


func _eco() -> Economy:
	return Game.eco


func _ready() -> void:
	_rng.randomize()
	_build_ground()
	_cursor = _make_frame()
	_select_box = _make_frame()
	_select_box.material_override = _material(Color(1, 0.9, 0.2, 0.45), true)
	_select_box.visible = false
	_ghost = MeshInstance3D.new()
	_ghost.mesh = BoxMesh.new()
	_ghost.visible = false
	add_child(_ghost)
	_ghost_sign = Models.own("signs/estimate")
	if _ghost_sign == null:
		_ghost_sign = Node3D.new()
	_ghost_sign.visible = false
	add_child(_ghost_sign)
	# la scritta sta su tutte e due le facce della tabella (il cartellino gira verso la telecamera)
	_ghost_label = _sign_text(40, Vector3(0, ESTIMATE_TEXT_Y, 0.03))
	_ghost_label_back = _sign_text(40, Vector3(0, ESTIMATE_TEXT_Y, -0.03))
	_ghost_label_back.rotation.y = PI
	_ghost_sign.add_child(_ghost_label)
	_ghost_sign.add_child(_ghost_label_back)
	if _ghost_sign.get_child_count() == 2:
		# modello mancante: solo la scritta, come prima
		_ghost_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_ghost_label.no_depth_test = true
		_ghost_label_back.visible = false
	_car_root = Node3D.new()
	add_child(_car_root)
	_walker_root = Node3D.new()
	add_child(_walker_root)
	Game.city_changed.connect(refresh)
	refresh()


# ---------------------------------------------------------------- coordinate
static func cell_center(pos: Vector2i) -> Vector3:
	var half := B.GRID_SIZE / 2.0
	return Vector3(pos.x - half + 0.5, 0.0, pos.y - half + 0.5)


## Punto 3D appena sopra l'edificio (per il fumetto degli eventi)
func top_of(pos: Vector2i) -> Vector3:
	var top := 0.3
	var n: Node3D = _building_nodes.get(pos)
	if n != null and is_instance_valid(n):
		var stack: Array = [n]
		while not stack.is_empty():
			var c: Node = stack.pop_back()
			if c.name == "Avviso":
				continue
			if c is VisualInstance3D and not (c is Label3D):
				var vi := c as VisualInstance3D
				var box := vi.global_transform * vi.get_aabb()
				top = maxf(top, box.end.y)
			stack.append_array(c.get_children())
	return cell_center(pos) + Vector3(0, top + 0.15, 0)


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
		var cell := _mouse_cell((event as InputEventMouseMotion).position)
		if cell != hover:
			hover = cell
			_on_hover_changed()
		if _painting and cell != _last_paint and _eco().in_grid(cell):
			# il mouse può saltare dei lotti se si muove veloce: riempie i buchi
			for c in _cells_between(_last_paint, cell):
				_paint(c)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if not mb.pressed:
			_painting = false
			return
		var cell := _mouse_cell(mb.position)
		if _eco().in_grid(cell):
			_on_click(cell)
	elif event is InputEventKey:
		var ke := event as InputEventKey
		if not ke.pressed or ke.echo:
			return
		var key := ke.physical_keycode
		if key == KEY_ESCAPE:
			set_mode(Mode.SELECT)
		elif key == KEY_V:
			cycle_overlay()


func _on_click(cell: Vector2i) -> void:
	match mode:
		Mode.BUILD:
			if build_type == "strada":
				_painting = true
				_paint(cell)
			else:
				Game.build(build_type, cell)
		Mode.BULLDOZE:
			_painting = true
			_bulldoze_roads = _eco().type_at(cell) == "strada"
			_paint(cell)
		Mode.MOVE:
			if Game.move(selected, cell):
				selected = cell
				set_mode(Mode.SELECT)
		Mode.SELECT:
			selected = cell
			_update_selection()
			cell_clicked.emit(cell)


func _cells_between(from: Vector2i, to: Vector2i) -> Array:
	# lotti da "from" (escluso) a "to" (incluso), sempre lato con lato,
	# muovendosi un passo alla volta verso la destinazione
	var out: Array = []
	if not _eco().in_grid(from):
		return [to]
	var c := from
	while c != to:
		var d := to - c
		if absi(d.x) >= absi(d.y):
			c.x += signi(d.x)
		else:
			c.y += signi(d.y)
		out.append(c)
	return out


func _paint(cell: Vector2i) -> void:
	# costruire strade o toglierle tenendo premuto e trascinando
	_last_paint = cell
	if mode == Mode.BUILD and not _eco().buildings.has(cell):
		Game.build(build_type, cell)
	elif mode == Mode.BULLDOZE and _eco().buildings.has(cell) and (_eco().type_at(cell) == "strada") == _bulldoze_roads:
		Game.remove_at(cell)


func set_mode(m: Mode, type: String = "") -> void:
	mode = m
	build_type = type
	_painting = false
	_restart_heatmap()
	_on_hover_changed()
	_update_selection()
	cell_clicked.emit(selected)


func cycle_overlay() -> void:
	overlay = ((overlay + 1) % OVERLAY_NAMES.size()) as Overlay
	_paint_tiles()
	overlay_changed.emit()


func overlay_name() -> String:
	return OVERLAY_NAMES[overlay]


# ---------------------------------------------------------------- stima mentre si costruisce
func _restart_heatmap() -> void:
	_heat_values = {}
	_heat_queue = []
	if mode == Mode.BUILD and build_type != "" and build_type != "strada":
		var e := _eco()
		for x in B.GRID_SIZE:
			for y in B.GRID_SIZE:
				var p := Vector2i(x, y)
				if e.cell_unlocked(p) and not e.buildings.has(p):
					# senza strada collegata il valore è zero: non serve stimarlo
					if e._touches_connected_road(p):
						_heat_queue.append(p)
					else:
						_heat_values[p] = 0.0
	_paint_tiles()


func _process(delta: float) -> void:
	if not _heat_queue.is_empty():
		var batch: Array = _heat_queue.slice(0, HEAT_PER_FRAME)
		_heat_queue = _heat_queue.slice(HEAT_PER_FRAME)
		var res: Dictionary = _eco().preview(build_type, batch)
		for p in res:
			_heat_values[p] = res[p]["value"]
		_paint_tiles()
	_time += delta
	_update_cars(delta)
	_update_walkers(delta)
	_animate_signs()


func _on_hover_changed() -> void:
	hover_preview = {}
	if mode == Mode.BUILD and build_type != "" and _eco().cell_unlocked(hover) and not _eco().buildings.has(hover):
		var res: Dictionary = _eco().preview(build_type, [hover])
		hover_preview = res.get(hover, {})
	_update_cursor()
	hover_changed.emit()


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


var _woods := _make_woods_noise()


static func _make_woods_noise() -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.seed = 7
	n.frequency = 0.18
	return n


## Prato a colore pieno, come i modelli a blocchi (niente trama: i ciuffi d'erba,
## i fiori e i sassi sono modelli veri, vedi Models.ground_bits)
func _ground_material(color: Color) -> StandardMaterial3D:
	var key := "ground" + str(color)
	if not _mat_cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 1.0
		_mat_cache[key] = m
	return _mat_cache[key]


func _box(size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = size
	mi.mesh = m
	mi.position = pos
	mi.material_override = _material(color)
	return mi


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
	# zolla sotto la città (erba, terra e roccia a strati)
	var base := Models.own("ground/base")
	if base != null:
		add_child(base)
	else:
		add_child(_box(Vector3(B.GRID_SIZE + 1, 0.3, B.GRID_SIZE + 1), Vector3(0, -0.26, 0), Color(0.35, 0.32, 0.28)))
	# la strada che arriva da fuori fino all'ingresso: terrapieno + i nostri pezzi di strada
	var c := cell_center(B.ENTRANCE)
	for i in range(1, ENTRANCE_ROAD + 1):
		var p := c + Vector3(-i, 0, 0)
		var bank := Models.own("ground/embankment_end" if i == ENTRANCE_ROAD else "ground/embankment")
		var piece := Models.road(["E", "W"])
		if bank == null or piece == null:
			add_child(_box(Vector3(1.0, 0.04, 0.9), p + Vector3(0, -0.03, 0), Color(0.32, 0.32, 0.35)))
			continue
		bank.position = p
		add_child(bank)
		piece.position = p
		add_child(piece)
	# cartello di benvenuto accanto alla strada, con la scritta sulle due facce
	var sign := Models.own("signs/entrance")
	if sign != null:
		sign.position = c + Vector3(-2.0, 0, 0.66)   # sulla banchina a sud, la tabella guarda verso +Z
		for side in [1, -1]:
			var t := _sign_text(44, Vector3(0, 0.45, 0.04 * side))
			t.text = tr("Ingresso")
			t.modulate = Color.WHITE
			t.outline_modulate = Color(0.1, 0.2, 0.4)
			if side < 0:
				t.rotation.y = PI
			sign.add_child(t)
		add_child(sign)
	else:
		var entrance_sign := Label3D.new()
		entrance_sign.text = tr("Ingresso")
		entrance_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		entrance_sign.font_size = 48
		entrance_sign.outline_size = 12
		entrance_sign.pixel_size = 0.006
		entrance_sign.position = c + Vector3(-1.5, 0.6, 0)
		add_child(entrance_sign)


const ENTRANCE_ROAD := 5        # lotti di strada fuori dalla città
const ESTIMATE_TEXT_Y := 0.33   # centro della tabella del cartellino (signs/estimate)


## Scritta fissa su un cartello (non segue la telecamera: gira con il cartello)
func _sign_text(size: int, pos: Vector3) -> Label3D:
	var l := Label3D.new()
	l.font_size = size
	l.outline_size = 8
	l.pixel_size = 0.004
	l.position = pos
	l.font = Ui.font("Fredoka", 600)
	return l


func _make_frame() -> MeshInstance3D:
	var f := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = Vector3(1.0, 0.06, 1.0)
	f.mesh = m
	f.material_override = _material(Color(1, 1, 1, 0.35), true)
	add_child(f)
	return f


func refresh() -> void:
	for pos in _building_nodes:
		_building_nodes[pos].queue_free()
	_building_nodes = {}
	_markers = []
	var e := _eco()
	for pos in e.buildings:
		var b: Dictionary = e.buildings[pos]
		var node := _make_road_model(pos, b["level"]) if b["type"] == "strada" else _make_building_model(pos, b["type"], b["level"])
		if node == null:
			# modello mancante: blocchi colorati come prima
			node = _make_road(pos, b["level"]) if b["type"] == "strada" else _make_building(b["type"], b["level"])
		node.position = cell_center(pos)
		if b["type"] != "strada" and not e.active.has(pos):
			var mk := _warning_marker()
			node.add_child(mk)
			_markers.append(mk)
		add_child(node)
		_building_nodes[pos] = node
	_refresh_spec_look()
	_restart_heatmap()
	_on_hover_changed()
	_update_selection()


func _paint_tiles() -> void:
	var e := _eco()
	ground_tint = _ground_tint()
	var heat_max := 0.0
	for p in _heat_values:
		heat_max = maxf(heat_max, _heat_values[p])
	for pos in _tiles:
		var owned: bool = e.cell_unlocked(pos)
		var checker := 0.03 if (pos.x + pos.y) % 2 == 0 else 0.0
		# piccola differenza di tinta da un lotto all'altro (sempre la stessa per lo stesso lotto)
		var vary := float(absi(pos.x * 73856093 ^ pos.y * 19349663) % 7) / 6.0 * 0.04 - 0.02
		var col := Color(0.50 + checker + vary, 0.72 + checker, 0.40 - vary) if owned else Color(0.55 + checker, 0.55 + checker, 0.55)
		var textured := true
		if owned:
			col = col.lerp(Color(ground_tint.r, ground_tint.g, ground_tint.b), ground_tint.a)
		if not e.district_exists(e.district_of(pos)):
			col = Color(0.25, 0.27, 0.3)  # in questa regione il quartiere non esiste
		if mode == Mode.BUILD and _heat_values.has(pos):
			# stima: rosso = rende poco o niente, verde = il lotto migliore
			var v: float = _heat_values[pos]
			col = Color(0.75, 0.3, 0.3) if v <= 0.0 else Color(0.9, 0.85, 0.3).lerp(Color(0.2, 0.85, 0.3), v / maxf(heat_max, 0.0001))
			textured = false
		elif owned and overlay != Overlay.NONE:
			col = _overlay_color(pos, col)
			textured = false
		_tiles[pos].material_override = _ground_material(col) if textured else _material(col)


## Colore del terreno secondo le specializzazioni (alfa = quanto pesa):
## bosco verde scuro, cemento grigio, piastrelle color sabbia
func _ground_tint() -> Color:
	var tints := {"eco": Color(0.2, 0.55, 0.22), "industria": Color(0.58, 0.58, 0.6), "turismo": Color(0.9, 0.8, 0.6)}
	var out := Color(0, 0, 0, 0)
	var weight := 0.0
	for look in _spec_looks():
		var w: float = look[1] / 3.0
		var c: Color = tints[look[0]]
		out = c if weight == 0.0 else out.lerp(c, w / (weight + w))
		weight += w
	out.a = clampf(weight, 0.0, 1.0) * 0.85
	return out


## Lotti vuoti riempiti e atmosfera (cielo, luce, foschia) secondo le specializzazioni
func _refresh_spec_look() -> void:
	for f in _fillers:
		f.queue_free()
	_fillers = []
	var e := _eco()
	var looks := _spec_looks()
	for x in B.GRID_SIZE:
		for y in B.GRID_SIZE:
			var p := Vector2i(x, y)
			if not e.cell_unlocked(p) or e.buildings.has(p):
				continue
			var h := absi(p.x * 92821 ^ p.y * 68917) % 100
			var f: Node3D = null
			if not looks.is_empty():
				var look: Array = looks[h % looks.size()]
				var stage: int = look[1]
				if look[0] == "eco":
					# boschi a macchie: un rumore lento decide dove gli alberi si addensano,
					# così i lotti pieni stanno vicini invece di essere sparsi a caso
					var n := (_woods.get_noise_2d(p.x, p.y) + 1.0) / 2.0
					var limit: float = [1.0, 0.68, 0.56, 0.44][stage]
					if n >= limit:
						var count := clampi(1 + int((n - limit) * 14.0), 1, 6)
						f = Models.tree_cluster(h * 7919 + p.x, count)
				elif h < [0, 15, 35, 60][stage]:
					# look 1: 15% dei lotti vuoti, look 2: 35%, look 3: 60%
					f = Models.lot_filler(look[0], h / 7)
			if f == null:
				# prato: ciuffi d'erba, fiori e sassi qua e là
				f = Models.ground_bits(p)
			if f == null:
				continue
			f.position = cell_center(p)
			add_child(f)
			_fillers.append(f)
	_apply_atmosphere()


func _apply_atmosphere() -> void:
	if env == null or sun == null:
		return
	var eco_s: int = _eco().spec_stage("eco")
	var ind_s: int = _eco().spec_stage("industria")
	var tur_s: int = _eco().spec_stage("turismo")
	var sky_mat: ProceduralSkyMaterial = null
	if env.sky != null:
		sky_mat = env.sky.sky_material as ProceduralSkyMaterial
	# cielo: più azzurro per l'ecologica, grigio per l'industriale
	if sky_mat != null:
		var top := Color(0.35, 0.6, 0.95).lerp(Color(0.2, 0.55, 1.0), eco_s / 3.0).lerp(Color(0.5, 0.52, 0.55), ind_s / 3.0 * 0.8)
		var horizon := Color(0.75, 0.85, 0.95).lerp(Color(0.95, 0.85, 0.7), tur_s / 3.0 * 0.6).lerp(Color(0.7, 0.68, 0.62), ind_s / 3.0 * 0.8)
		sky_mat.sky_top_color = top
		sky_mat.sky_horizon_color = horizon
		sky_mat.ground_horizon_color = horizon
		# colori "di giorno": il ciclo giorno/notte (day_night.gd) parte da questi
		sky_mat.set_meta("day_top", top)
		sky_mat.set_meta("day_horizon", horizon)
	# foschia della città industriale
	env.fog_enabled = ind_s > 0
	env.fog_light_color = Color(0.6, 0.6, 0.62)
	env.fog_density = 0.006 * ind_s
	# luce: calda per la turistica, più viva per l'ecologica
	sun.light_color = Color(1, 1, 1).lerp(Color(1.0, 0.88, 0.7), tur_s / 3.0 * 0.7)
	sun.light_energy = 1.1 + 0.1 * eco_s - 0.1 * ind_s
	sun.set_meta("day_color", sun.light_color)
	sun.set_meta("day_energy", sun.light_energy)


func _overlay_color(pos: Vector2i, base: Color) -> Color:
	var e := _eco()
	match overlay:
		Overlay.HAPPINESS:
			if e.house_happiness.has(pos):
				return Color(0.85, 0.2, 0.2).lerp(Color(0.2, 0.85, 0.3), e.house_happiness[pos] / 100.0)
			return base.darkened(0.3)
		Overlay.ENERGY:
			for s in e.energy_sources:
				if Economy._dist(pos, s[0]) <= s[1]:
					return Color(0.95, 0.9, 0.35)
			return base.darkened(0.4)
		Overlay.ROADS:
			if e.connected_roads.has(pos) or e.active.has(pos):
				return Color(0.3, 0.6, 0.95)
			if e.buildings.has(pos):
				return Color(0.85, 0.25, 0.25)
			return base.darkened(0.3)
	return base


const SIDE_DIRS := {"E": Vector2i(1, 0), "W": Vector2i(-1, 0), "S": Vector2i(0, 1), "N": Vector2i(0, -1)}


func _make_road_model(pos: Vector2i, level: int) -> Node3D:
	var e := _eco()
	var open: Array = []
	for side in SIDE_DIRS:
		if e.type_at(pos + SIDE_DIRS[side]) == "strada":
			open.append(side)
	if pos == B.ENTRANCE and not open.has("W"):
		open.append("W")   # la strada che arriva da fuori
	var piece := Models.road(open)
	if piece == null:
		return null
	var root := Node3D.new()
	root.add_child(piece)
	if open.size() >= 3:
		_add_crossing(root, open)
	if level >= 2:
		# viale: alberi e lampioni sui marciapiedi
		var corners := [Vector3(-0.42, 0, -0.42), Vector3(0.42, 0, 0.42)]
		for i in corners.size():
			var deco := Models.small_tree() if i == 0 else Models.street_light()
			if deco != null:
				deco.position = corners[i]
				deco.scale = Vector3.ONE * 0.7
				root.add_child(deco)
	# specializzazioni: decorazioni sul marciapiede, più fitte a ogni livello di look
	var looks := _spec_looks()
	if not looks.is_empty():
		var h := absi(pos.x * 7 + pos.y * 13)
		var look: Array = looks[h % looks.size()]
		var stage: int = look[1]
		if h % (4 - stage) == 0:
			var sd := Models.deco(look[0], (h / 3) % stage)
			if sd != null:
				sd.position = Vector3(0.42, 0, -0.42)
				root.add_child(sd)
	return root


## Incrocio = strada con almeno 3 strade accanto: ha strisce pedonali e semafori
func _is_intersection(pos: Vector2i) -> bool:
	var e := _eco()
	if e.type_at(pos) != "strada":
		return false
	var n := 0
	for side in SIDE_DIRS:
		if e.type_at(pos + SIDE_DIRS[side]) == "strada":
			n += 1
	return n >= 3


## Verde per chi va est-ovest (true) o nord-sud (false); ogni incrocio ha il suo ritmo
func _light_ew(pos: Vector2i) -> bool:
	var offset := float(absi(pos.x * 3 + pos.y * 5) % 4) * 1.0
	return fmod(_time + offset, LIGHT_CYCLE) < LIGHT_CYCLE / 2.0


func _add_crossing(root: Node3D, open: Array) -> void:
	# strisce pedonali su ogni lato aperto dell'incrocio (righe bianche parallele alle auto)
	var white := _material(Color(0.95, 0.95, 0.95))
	for side in open:
		var d: Vector2i = SIDE_DIRS[side]
		for i in 5:
			var off := -0.24 + i * 0.12
			var stripe := MeshInstance3D.new()
			var m := BoxMesh.new()
			m.size = Vector3(0.12, 0.006, 0.05) if d.x != 0 else Vector3(0.05, 0.006, 0.12)
			stripe.mesh = m
			stripe.material_override = white
			stripe.position = Vector3(d.x * WALK_CORNER, 0.025, off) if d.x != 0 else Vector3(off, 0.025, d.y * WALK_CORNER)
			root.add_child(stripe)
	# due semafori agli angoli opposti
	for c in [Vector3(0.46, 0, 0.46), Vector3(-0.46, 0, -0.46)]:
		var tl := Models.traffic_light()
		if tl != null:
			tl.position = c
			tl.scale = Vector3.ONE * 0.8
			root.add_child(tl)


## Specializzazioni con un look attivo: [[albero, livello 1-3], ...]
func _spec_looks() -> Array:
	var out: Array = []
	for t in B.SPEC_TREE_ORDER:
		var st: int = _eco().spec_stage(t)
		if st > 0:
			out.append([t, st])
	return out


func _make_building_model(pos: Vector2i, type: String, level: int) -> Node3D:
	# ogni ramo completato aggiunge i suoi pezzi al modello (assets/models/<tipo>/vNN_b<maschera>.glb)
	var branches: Array = _eco().branches_completed(type)
	var milestones: int = branches.size()
	if type == "negozio" and _eco().spec_stage("turismo") >= 3:
		milestones += 1   # città turistica completa: i negozi diventano grattacieli prima
	var node := Models.building(type, level, pos, milestones, branches)
	if node == null:
		return null
	for bd in Models.BUILDING_DECOS:
		var types: Array = bd[1]
		if types.has(type) and _eco().spec_stage(bd[0]) >= bd[5]:
			var extra := Models.sized(bd[2], bd[3])
			if extra != null:
				extra.position = bd[4]
				node.add_child(extra)
				if bd[2] == "industrial/chimney-large":
					extra.add_child(Models.smoke(Models._top(extra)))
	# girato verso la prima strada accanto (si suppone che il davanti del modello guardi verso +Z)
	for side in SIDE_DIRS:
		var d: Vector2i = SIDE_DIRS[side]
		if _eco().type_at(pos + d) == "strada":
			node.rotation.y = atan2(float(d.x), float(d.y))
			break
	return node


func _make_road(pos: Vector2i, level: int) -> Node3D:
	var root := Node3D.new()
	var viale := level >= 2
	root.add_child(_box(Vector3(1.0, 0.04, 1.0), Vector3(0, 0.02, 0), Color(0.45, 0.45, 0.48) if viale else Color(0.32, 0.32, 0.35)))
	# segnaletica centrale nella direzione delle strade vicine
	var e := _eco()
	var horiz := e.type_at(pos + Vector2i(1, 0)) == "strada" or e.type_at(pos + Vector2i(-1, 0)) == "strada" or pos == B.ENTRANCE
	var vert := e.type_at(pos + Vector2i(0, 1)) == "strada" or e.type_at(pos + Vector2i(0, -1)) == "strada"
	var line_col := Color(0.95, 0.95, 0.95)
	if horiz:
		root.add_child(_box(Vector3(0.5, 0.01, 0.05), Vector3(0, 0.045, 0), line_col))
	if vert:
		root.add_child(_box(Vector3(0.05, 0.01, 0.5), Vector3(0, 0.045, 0), line_col))
	if viale:
		# alberelli ai bordi
		for corner in [Vector3(-0.4, 0, -0.4), Vector3(0.4, 0, 0.4)]:
			root.add_child(_box(Vector3(0.12, 0.25, 0.12), corner + Vector3(0, 0.15, 0), Color(0.15, 0.55, 0.2)))
	return root


func _make_building(type: String, level: int) -> Node3D:
	var d: Dictionary = B.BUILDINGS[type]
	var root := Node3D.new()
	# altezza: cresce un po' con i gradi comprati di quel tipo e di più con ogni ramo completato
	var milestones: int = _eco().branches_completed(type).size()
	var h: float = d["height"] * (1.0 + 0.02 * _eco().branch_total(type)) * (1.0 + 0.35 * milestones)
	var w := 0.9 if type == "parco" else 0.7
	root.add_child(_box(Vector3(w, h, w), Vector3(0, h / 2.0, 0), d["color"]))
	if type != "parco":
		# tetto più scuro, per leggere meglio la forma dall'alto
		root.add_child(_box(Vector3(0.76, 0.08, 0.76), Vector3(0, h + 0.04, 0), (d["color"] as Color).darkened(0.35)))
	else:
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


func _warning_marker() -> Node3D:
	# punto esclamativo rosso sopra gli edifici che non toccano una strada collegata
	var m := Models.own("signs/warning")
	if m != null:
		var holder := Node3D.new()
		holder.name = "Avviso"
		holder.add_child(m)
		holder.position = Vector3(0, 1.5, 0)
		return holder
	var l := Label3D.new()
	l.name = "Avviso"
	l.text = "!"
	l.modulate = Color(1, 0.2, 0.2)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 96
	l.outline_size = 16
	l.pixel_size = 0.006
	l.position = Vector3(0, 1.8, 0)
	return l


func _update_cursor() -> void:
	var e := _eco()
	var vis: bool = e.in_grid(hover)
	_cursor.visible = vis
	_ghost.visible = false
	_ghost_sign.visible = false
	if not vis:
		return
	_cursor.position = cell_center(hover) + Vector3(0, 0.03, 0)
	var cursor_col := Color(1, 1, 1, 0.35)
	if mode == Mode.BUILD and build_type != "":
		var ok: bool = e.can_build(build_type, hover) == ""
		var d: Dictionary = B.BUILDINGS[build_type]
		var gh: float = maxf(d["height"], 0.05)
		(_ghost.mesh as BoxMesh).size = Vector3(0.7 if build_type != "strada" else 1.0, gh, 0.7 if build_type != "strada" else 1.0)
		_ghost.position = cell_center(hover) + Vector3(0, gh / 2.0, 0)
		var c: Color = d["color"] if ok else Color(1, 0.2, 0.2)
		_ghost.material_override = _material(Color(c.r, c.g, c.b, 0.5), true)
		_ghost.visible = true
		if not hover_preview.is_empty():
			_show_estimate(cell_center(hover) + Vector3(0, gh + 0.08, 0), Game.eco.value_text(build_type, hover_preview["value"]), hover_preview["value"] > 0.0)
	elif mode == Mode.MOVE:
		var ok: bool = e.cell_unlocked(hover) and not e.buildings.has(hover)
		cursor_col = Color(0.3, 1, 0.3, 0.35) if ok else Color(1, 0.3, 0.3, 0.35)
	elif mode == Mode.BULLDOZE:
		cursor_col = Color(1, 0.5, 0.1, 0.5)
	_cursor.material_override = _material(cursor_col, true)


func _update_selection() -> void:
	var vis: bool = mode == Mode.SELECT and _eco().in_grid(selected)
	_select_box.visible = vis
	if vis:
		_select_box.position = cell_center(selected) + Vector3(0, 0.04, 0)


# ---------------------------------------------------------------- macchine (solo grafica)
func _update_cars(delta: float) -> void:
	var roads: Dictionary = _eco().connected_roads
	var per_road := B.CARS_PER_ROAD * (0.6 if _eco().spec_stage("eco") >= 3 else 1.0)   # città ecologica: meno traffico
	var wanted := mini(B.CARS_MAX, int(roads.size() * per_road)) if Settings.show_cars else 0
	# togli le macchine in eccesso o finite su strade che non esistono più
	for car in _cars.duplicate():
		if _cars.size() > wanted or not roads.has(car["from"]) or not roads.has(car["to"]):
			car["node"].queue_free()
			_cars.erase(car)
	while _cars.size() < wanted and roads.size() > 1:
		var keys := roads.keys()
		var start: Vector2i = keys[_rng.randi_range(0, keys.size() - 1)]
		var car := {"node": _make_car(), "from": start, "to": _next_cell(start, start), "t": _rng.randf()}
		_car_root.add_child(car["node"])
		_cars.append(car)
	for car in _cars:
		# semaforo rosso all'incrocio davanti: l'auto si ferma prima delle strisce
		var to_cell: Vector2i = car["to"]
		var from_cell: Vector2i = car["from"]
		var going_ew := from_cell.y == to_cell.y
		var red := _is_intersection(to_cell) and _light_ew(to_cell) != going_ew
		var step: float = delta * B.CAR_SPEED
		if red and car["t"] <= 0.4 and car["t"] + step > 0.4:
			continue
		car["t"] += step
		if car["t"] >= 1.0:
			car["t"] -= 1.0
			var prev: Vector2i = car["from"]
			car["from"] = car["to"]
			car["to"] = _next_cell(car["to"], prev)
		var a := cell_center(car["from"])
		var b := cell_center(car["to"])
		var dir := b - a
		var node: Node3D = car["node"]
		if dir.length() > 0.01:
			# guida a destra: spostata di lato rispetto al centro della strada
			var side := Vector3(-dir.z, 0, dir.x).normalized() * 0.18
			node.position = a.lerp(b, car["t"]) + side + Vector3(0, 0.1, 0)
			node.rotation.y = atan2(dir.x, dir.z)
		else:
			node.position = a + Vector3(0, 0.1, 0)


func _next_cell(cell: Vector2i, came_from: Vector2i) -> Vector2i:
	var roads: Dictionary = _eco().connected_roads
	var options: Array = []
	for n in Economy.N4:
		var p: Vector2i = cell + n
		if roads.has(p) and p != came_from:
			options.append(p)
	if options.is_empty():
		return came_from if roads.has(came_from) else cell  # vicolo cieco: torna indietro
	return options[_rng.randi_range(0, options.size() - 1)]


func _make_car() -> Node3D:
	var extra: Array = []
	for t in Models.SPEC_CARS:
		if _eco().spec_stage(t) >= 3:
			extra += Models.SPEC_CARS[t]
	var model := Models.car(_rng, 0.4, extra)
	if model != null:
		model.get_child(0).position.y -= 0.08   # la radice sta 0.1 sopra la strada
		return model
	var root := Node3D.new()
	var col := Color.from_hsv(_rng.randf(), 0.7, 0.95)
	root.add_child(_box(Vector3(0.2, 0.12, 0.36), Vector3.ZERO, col))
	root.add_child(_box(Vector3(0.16, 0.08, 0.18), Vector3(0, 0.1, -0.02), col.darkened(0.3)))
	return root


# ---------------------------------------------------------------- abitanti (solo grafica)
# Segnaposto in stile "testa grande, corpo piccolo": verranno sostituiti dai modelli veri.
# Gli abitanti camminano sui marciapiedi: ogni lotto di strada ha 4 "angoli" di marciapiede
# (corner = segni x/z). Si spostano da un angolo all'altro restando sul marciapiede e
# attraversano la strada solo agli incroci, dove ci sono le strisce pedonali.
const WALK_CORNER := 0.40


func _corner_pos(cell: Vector2i, corner: Vector2i) -> Vector3:
	return cell_center(cell) + Vector3(corner.x * WALK_CORNER, 0, corner.y * WALK_CORNER)


## Mosse possibili da un angolo: [cella, angolo]
func _walk_options(cell: Vector2i, corner: Vector2i) -> Array:
	var roads: Dictionary = _eco().connected_roads
	var out: Array = []
	var cross_ok := _is_intersection(cell)
	var east := cell + Vector2i(corner.x, 0)    # la strada da quel lato (se c'è)
	var south := cell + Vector2i(0, corner.y)
	# 1) al lotto accanto lungo la strada, restando sullo stesso marciapiede
	if roads.has(east):
		out.append([east, Vector2i(-corner.x, corner.y)])
	if roads.has(south):
		out.append([south, Vector2i(corner.x, -corner.y)])
	# 2) all'altro angolo dello stesso lotto: se il lato è aperto su una strada è un attraversamento
	if not roads.has(south) or cross_ok:
		out.append([cell, Vector2i(-corner.x, corner.y)])
	if not roads.has(east) or cross_ok:
		out.append([cell, Vector2i(corner.x, -corner.y)])
	return out


func _update_walkers(delta: float) -> void:
	var e := _eco()
	var roads: Dictionary = e.connected_roads
	var crowd := 1.0 + 0.5 * e.spec_stage("turismo")   # città turistica: strade piene di gente
	var wanted := mini(int(B.WALKERS_MAX * crowd), int(e.citizens / B.WALKERS_PER_CITIZENS * crowd)) if Settings.show_walkers else 0
	for w in _walkers.duplicate():
		if _walkers.size() > wanted or not roads.has(w["cell"]) or not roads.has(w["to_cell"]):
			w["node"].queue_free()
			_walkers.erase(w)
	while _walkers.size() < wanted and roads.size() > 1:
		var keys := roads.keys()
		var start: Vector2i = keys[_rng.randi_range(0, keys.size() - 1)]
		var corner := Vector2i(1 if _rng.randf() < 0.5 else -1, 1 if _rng.randf() < 0.5 else -1)
		var model := Models.walker(_rng)
		var w := {"node": model if model != null else _make_walker(), "cell": start, "corner": corner,
			"to_cell": start, "to_corner": corner, "t": 1.0, "phase": _rng.randf() * TAU,
			"prev_cell": start, "prev_corner": corner}
		_walker_root.add_child(w["node"])
		_walkers.append(w)
	for w in _walkers:
		var a := _corner_pos(w["cell"], w["corner"])
		var b := _corner_pos(w["to_cell"], w["to_corner"])
		var dist := maxf(a.distance_to(b), 0.05)
		w["t"] += delta * B.WALKER_SPEED / dist
		w["phase"] += delta * 10.0
		if w["t"] >= 1.0:
			# arrivato: sceglie la prossima mossa (senza tornare indietro, se può)
			w["prev_cell"] = w["cell"]
			w["prev_corner"] = w["corner"]
			w["cell"] = w["to_cell"]
			w["corner"] = w["to_corner"]
			var opts := _walk_options(w["cell"], w["corner"])
			var forward: Array = []
			for o in opts:
				if not (o[0] == w["prev_cell"] and o[1] == w["prev_corner"]):
					forward.append(o)
			if forward.is_empty():
				forward = opts
			if forward.is_empty():
				w["t"] = 1.0
				continue
			var pick: Array = forward[_rng.randi_range(0, forward.size() - 1)]
			w["to_cell"] = pick[0]
			w["to_corner"] = pick[1]
			w["t"] = 0.0
			a = _corner_pos(w["cell"], w["corner"])
			b = _corner_pos(w["to_cell"], w["to_corner"])
		var node: Node3D = w["node"]
		var bob := absf(sin(w["phase"])) * (0.006 if node.has_meta("limbs") else 0.015)
		node.position = a.lerp(b, clampf(w["t"], 0.0, 1.0)) + Vector3(0, bob, 0)
		Models.walk_pose(node, w["phase"])
		var dir := b - a
		if dir.length() > 0.01:
			node.rotation.y = atan2(dir.x, dir.z)


func _make_walker() -> Node3D:
	var root := Node3D.new()
	var shirt := Color.from_hsv(_rng.randf(), 0.6, 0.9)
	var skin: Color = [Color(0.98, 0.84, 0.7), Color(0.85, 0.65, 0.5), Color(0.6, 0.42, 0.3)][_rng.randi_range(0, 2)]
	var body := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.04
	cm.height = 0.14
	body.mesh = cm
	body.position = Vector3(0, 0.07, 0)
	body.material_override = _material(shirt)
	root.add_child(body)
	var head := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.06
	sm.height = 0.12
	head.mesh = sm
	head.position = Vector3(0, 0.2, 0)
	head.material_override = _material(skin)
	root.add_child(head)
	return root


# ---------------------------------------------------------------- cartelli
## Cartellino della stima: tabella verde (rende) o rossa (rende poco o niente),
## larga quanto il testo, girata verso la telecamera.
func _show_estimate(pos: Vector3, text: String, good: bool) -> void:
	_ghost_label.text = text
	_ghost_label_back.text = text
	var fill := Color(0.30, 0.72, 0.36) if good else Color(0.86, 0.30, 0.28)
	_ghost_label.modulate = Color.WHITE
	_ghost_label_back.modulate = Color.WHITE
	_ghost_label.outline_modulate = fill.darkened(0.45)
	_ghost_label_back.outline_modulate = fill.darkened(0.45)
	var board := _ghost_sign.find_child("tabella", true, false) as MeshInstance3D
	var frame := _ghost_sign.find_child("cornice", true, false) as Node3D
	if board != null and frame != null:
		var font: Font = _ghost_label.font if _ghost_label.font != null else ThemeDB.fallback_font
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _ghost_label.font_size).x * _ghost_label.pixel_size
		var sx := maxf(w + 0.12, 0.3)   # la tabella del modello è larga 1
		board.scale.x = sx / 0.94
		frame.scale.x = sx / 0.94
		board.material_override = _material(fill)
	_ghost_sign.position = pos
	_ghost_sign.visible = true
	_face_camera(_ghost_sign)


func _face_camera(n: Node3D) -> void:
	if camera == null:
		return
	var d := camera.global_position - n.global_position
	n.rotation.y = atan2(d.x, d.z)


## "!" che gira piano e saltella, così si nota anche da lontano
func _animate_signs() -> void:
	for mk in _markers:
		if not is_instance_valid(mk):
			continue
		var m := mk as Node3D
		m.rotation.y = _time * 1.5
		m.position.y = 1.5 + absf(sin(_time * 3.0)) * 0.12
	if _ghost_sign.visible:
		_face_camera(_ghost_sign)
