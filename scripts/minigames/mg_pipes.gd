extends "res://scripts/minigames/mg_base.gd"
## Collega i tubi: clicca un tubo per ruotarlo di 90 gradi.
## Dopo qualche secondo l'acqua parte da sinistra e avanza nei tubi, una cella alla volta:
## le celle già bagnate non si possono più ruotare.
## La griglia finisce quando l'acqua arriva a tutte le case, oppure quando non può più avanzare
## (dopo PIPES_LEAK_GRACE secondi ferma). Poi arriva la griglia successiva, più grande.
## Punti: 1 per ogni casa con l'acqua, più PIPES_GRID_BONUS per ogni griglia completa.
## Città più grande = l'acqua parte prima e avanza più veloce.

const N := 1
const E := 2
const S := 4
const W := 8
const DIRS := {N: Vector2i(0, -1), E: Vector2i(1, 0), S: Vector2i(0, 1), W: Vector2i(-1, 0)}
const OPP := {N: S, E: W, S: N, W: E}
const WATER := Color("#3FA9F5")
const DRY := Color("#9AA5B1")
const TILE := Color("#E9DFC9")
const TILE_WET := Color("#D3E9F7")
## Sprite dai modellini 3D (tools/models3d/blocks/sprite_minigiochi.py), visti dall'alto.
## Lati aperti dei pezzi nel verso base; il codice li ruota di 90 gradi in senso orario.
## Se un file manca si disegna come prima con le forme semplici.
const SPRITES := "res://assets/ui/minigames/pipes/%s.png"
const PIECES := {"dritto": E | W, "curva": E | S, "t": E | W | S, "croce": N | E | S | W, "tappo": E}
var _tex_cache := {}


func _tex(name: String) -> Texture2D:
	if not _tex_cache.has(name):
		var path := SPRITES % name
		_tex_cache[name] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _tex_cache[name]


## Lati ruotati di 90 gradi in senso orario sullo schermo: N -> E -> S -> W -> N
static func _rot_cw(m: int) -> int:
	var out := 0
	if m & N:
		out |= E
	if m & E:
		out |= S
	if m & S:
		out |= W
	if m & W:
		out |= N
	return out


## [nome del pezzo, quarti di giro] per i lati aperti "m", oppure [] se nessun pezzo va bene
static func _piece_for(m: int) -> Array:
	for name in PIECES:
		var base: int = PIECES[name]
		for k in 4:
			if base == m:
				return [name, k]
			base = _rot_cw(base)
	return []


## Disegna i pezzi con gli sprite; false se mancano (si usa il disegno di prima)
func _draw_cell_sprites(p: Vector2i, r: Rect2, wet: bool) -> bool:
	var tile := _tex("mattonella_bagnata" if wet else "mattonella_asciutta")
	if tile == null:
		return false
	draw_texture_rect(tile, r.grow(-1), false)
	var piece := _piece_for(_mask[p])
	if not piece.is_empty():
		var tex := _tex("%s_%s" % [piece[0], "bagnato" if wet else "asciutto"])
		if tex == null:
			return false
		draw_set_transform(r.get_center(), piece[1] * PI / 2.0, Vector2.ONE)
		draw_texture_rect(tex, Rect2(-r.size / 2.0, r.size), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _targets.has(p):
		var house := _tex("casa_con_acqua" if wet else "casa_senza_acqua")
		if house != null:
			draw_texture_rect(house, Rect2(r.get_center() - r.size * 0.36, r.size * 0.72), false)
	return true

var _grid_no := 0          # griglia attuale (da 0)
var _size := 4
var _mask := {}            # Vector2i -> bit dei lati aperti
var _source := Vector2i.ZERO
var _targets: Array = []
var _wet := {}             # celle raggiunte dall'acqua
var _start := 0.0          # secondi prima che l'acqua parta
var _tick := 0.0           # secondi al prossimo passo dell'acqua
var _stuck := 0.0          # secondi da quando l'acqua è ferma
var _between := -1.0       # pausa tra una griglia e l'altra (>= 0 quando la griglia è finita)
var _last_ok := false      # l'ultima griglia era completa
var _points := 0
var _grids_done := 0
var _houses := 0
var _speed := 1.0


func _setup() -> void:
	time_limit = B.PIPES_DURATION
	time_left = time_limit
	_speed = lerpf(1.0, B.PIPES_HARD_MULT, city_level())
	_new_grid()


func _new_grid() -> void:
	var sizes: Array = B.PIPES_SIZES
	_size = sizes[mini(_grid_no, sizes.size() - 1)]
	_source = Vector2i(0, _size / 2)
	_generate(mini(B.PIPES_TARGETS_START + _grid_no, B.PIPES_TARGETS_MAX))
	_wet = {}
	_start = B.PIPES_START_DELAY * _speed
	_tick = 0.0
	_stuck = 0.0
	_between = -1.0


static func _rot(m: int) -> int:
	return ((m << 1) | (m >> 3)) & 15


func _generate(n_targets: int) -> void:
	# albero casuale che parte dalla sorgente e tocca tutte le celle: una soluzione esiste sempre
	_mask = {}
	for x in _size:
		for y in _size:
			_mask[Vector2i(x, y)] = 0
	var seen := {_source: true}
	var stack: Array = [_source]
	while not stack.is_empty():
		var c: Vector2i = stack.back()
		var options: Array = []
		for bit in DIRS:
			var n: Vector2i = c + DIRS[bit]
			if n.x >= 0 and n.y >= 0 and n.x < _size and n.y < _size and not seen.has(n):
				options.append(bit)
		if options.is_empty():
			stack.pop_back()
			continue
		var b: int = options[rng.randi_range(0, options.size() - 1)]
		var n2: Vector2i = c + DIRS[b]
		_mask[c] |= b
		_mask[n2] |= OPP[b]
		seen[n2] = true
		stack.append(n2)
	_mask[_source] |= W  # ingresso dell'acqua
	# case: celle alle estremità (un solo tubo)
	var ends: Array = []
	for p in _mask:
		if p != _source and _bits(_mask[p]) == 1:
			ends.append(p)
	ends.shuffle()
	_targets = ends.slice(0, n_targets)
	# mescola: ogni cella ruotata a caso (la sorgente resta giusta)
	for p in _mask:
		if p == _source:
			continue
		for i in rng.randi_range(0, 3):
			_mask[p] = _rot(_mask[p])


static func _bits(m: int) -> int:
	var c := 0
	for b in [N, E, S, W]:
		if m & b:
			c += 1
	return c


## Un passo dell'acqua: bagna le celle collegate a quelle già bagnate. Restituisce quante ne ha bagnate.
func _advance() -> int:
	if _wet.is_empty():
		_wet[_source] = true
		return 1
	var add: Array = []
	for c in _wet:
		for bit in DIRS:
			if not (_mask[c] & bit):
				continue
			var n: Vector2i = c + DIRS[bit]
			if _mask.has(n) and not _wet.has(n) and (_mask[n] & OPP[bit]) and not add.has(n):
				add.append(n)
	for n in add:
		_wet[n] = true
	return add.size()


func _connected() -> int:
	var c := 0
	for t in _targets:
		if _wet.has(t):
			c += 1
	return c


func _cell_rect(p: Vector2i) -> Rect2:
	var g := grid_layout(_size, _size, area.grow_individual(-100, -10, 0, -10))
	return Rect2(g[0] + Vector2(p) * g[1], Vector2(g[1], g[1]))


func _on_press(pos: Vector2) -> void:
	if _between >= 0.0:
		return
	for p in _mask:
		if p != _source and not _wet.has(p) and _cell_rect(p).has_point(pos):
			_mask[p] = _rot(_mask[p])
			return


func _end_grid() -> void:
	var got := _connected()
	_houses += got
	_points += got
	_last_ok = got == _targets.size()
	if _last_ok:
		_points += B.PIPES_GRID_BONUS
		_grids_done += 1
	_between = 0.0


func _update(delta: float) -> void:
	if _between >= 0.0:
		_between += delta
		if _between > 1.0:
			_grid_no += 1
			_new_grid()
		return
	if _start > 0.0:
		_start -= delta
		return
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = B.PIPES_FLOW_STEP * _speed
	if _advance() > 0:
		_stuck = 0.0
		if _connected() == _targets.size():
			_end_grid()
	else:
		_stuck += B.PIPES_FLOW_STEP * _speed
		if _stuck >= B.PIPES_LEAK_GRACE:
			_end_grid()


# ---------------- disegno ----------------
func _draw_game() -> void:
	for p in _mask:
		var r := _cell_rect(p)
		var wet := _wet.has(p)
		if _draw_cell_sprites(p, r, wet):
			continue
		draw_rect(r.grow(-2), TILE_WET if wet else TILE)
		draw_rect(r.grow(-2), Ui.PANEL_BORDER, false, 2.0)
		var c := r.get_center()
		var col := WATER if wet else DRY
		var w := r.size.x * 0.24
		for bit in DIRS:
			if _mask[p] & bit:
				var d := Vector2(DIRS[bit])
				draw_line(c, c + d * r.size.x / 2.0, col.darkened(0.25), w + 6.0)
				draw_line(c, c + d * r.size.x / 2.0, col, w)
		draw_circle(c, w / 2.0 + 3.0, col.darkened(0.25))
		draw_circle(c, w / 2.0, col)
		if _targets.has(p):
			_draw_house(c, r.size.x * 0.34, wet)
	# serbatoio a sinistra
	var sr := _cell_rect(_source)
	var tank := Rect2(Vector2(sr.position.x - 90, sr.get_center().y - 50), Vector2(70, 100))
	draw_line(Vector2(tank.end.x, sr.get_center().y), Vector2(sr.position.x, sr.get_center().y), WATER, sr.size.x * 0.24)
	var tank_tex := _tex("serbatoio")
	if tank_tex != null:
		draw_texture_rect(tank_tex, tank, false)
	else:
		draw_rect(tank, WATER)
		draw_rect(tank, Ui.TEXT, false, 3.0)
	if _between < 0.0 and _start > 0.0:
		draw_text_center(tank.get_center(), str(ceili(_start)), 40, Ui.WHITE)
		draw_text_center(Vector2(tank.get_center().x, tank.position.y - 22), tr("L'acqua parte tra"), 18)
	if _between >= 0.0:
		var msg := tr("Tutte le case hanno l'acqua!") if _last_ok else tr("L'acqua non passa più")
		draw_text_center(area.get_center(), msg, 36, Ui.POS_TEXT if _last_ok else Ui.NEG_TEXT)


func _draw_house(c: Vector2, s: float, wet: bool) -> void:
	var body := Rect2(c - Vector2(s, s * 0.6), Vector2(s * 2.0, s * 1.5))
	draw_rect(body, Ui.POS_FILL if wet else Color("#F2B233"))
	draw_rect(body, Ui.TEXT, false, 2.0)
	var roof := PackedVector2Array([body.position + Vector2(-6, 0), Vector2(c.x, c.y - s * 1.4), Vector2(body.end.x + 6, body.position.y)])
	draw_colored_polygon(roof, Color("#E8735A"))
	draw_polyline(PackedVector2Array([roof[0], roof[1], roof[2], roof[0]]), Ui.TEXT, 2.0)


func _status_text() -> String:
	return tr("Griglia %d  -  Case con l'acqua %d/%d  -  Punti %d") % [_grid_no + 1, _connected(), _targets.size(), _points]


## Case della griglia in corso che hanno già l'acqua (contano anche se il tempo finisce)
func _current() -> int:
	return _connected() if _between < 0.0 else 0


func _result() -> float:
	return float(_points + _current()) / B.PIPES_TARGET


func _result_text() -> String:
	return tr("Griglie complete: %d, case con l'acqua: %d") % [_grids_done, _houses + _current()]
