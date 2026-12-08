extends "res://scripts/minigames/mg_base.gd"
## Consegne in bici: la mappa è quella della tua città (le strade collegate).
## Parti dall'ingresso; clicca o trascina sulle strade accanto alla bici per muoverti.
## Passa sui lotti segnati per consegnare i pacchi. Meno passi fai, più guadagni:
## una città con strade ben fatte rende il giro più facile.
## Se la città ha ancora poche strade, si usa un quartiere di prova.

const B2 = preload("res://scripts/balance.gd")

var _roads := {}           # Vector2i -> true
var _buildings := {}       # Vector2i -> tipo (solo per disegnare)
var _origin := Vector2i.ZERO
var _cols := 10
var _rows := 10
var _bike := Vector2i.ZERO
var _stops: Array = []     # lotti di strada dove consegnare
var _done := {}
var _steps := 0
var _best := 1
var _trail: Array = []
var _end_wait := -1.0
var _demo := false


func _setup() -> void:
	time_limit = B.BIKE_DURATION
	time_left = time_limit
	var e = Game.eco
	_roads = e.connected_roads.duplicate()
	for p in e.active:
		_buildings[p] = e.buildings[p]["type"]
	_bike = B2.ENTRANCE
	_pick_stops()
	if _roads.size() < 8 or _stops.size() < 2:
		_make_demo()
		_pick_stops()
	# riquadro da disegnare: tutte le strade
	var minp := Vector2i(999, 999)
	var maxp := Vector2i(-999, -999)
	for p in _roads:
		minp = Vector2i(mini(minp.x, p.x), mini(minp.y, p.y))
		maxp = Vector2i(maxi(maxp.x, p.x), maxi(maxp.y, p.y))
	_origin = minp - Vector2i(1, 1)
	_cols = maxp.x - minp.x + 3
	_rows = maxp.y - minp.y + 3
	_best = _optimal()
	_trail = [_bike]


func _make_demo() -> void:
	# quartiere di prova 10x10: una strada ogni 3 lotti
	_demo = true
	_roads = {}
	_buildings = {}
	for x in 10:
		for y in 10:
			var p := Vector2i(x, y)
			if x % 3 == 0 or y % 3 == 0:
				_roads[p] = true
			elif rng.randf() < 0.7:
				_buildings[p] = ["casa", "negozio", "parco"][rng.randi_range(0, 2)]
	_bike = Vector2i(0, 0)


func _pick_stops() -> void:
	# lotti di strada davanti a edifici scelti a caso
	_stops = []
	var cand: Array = []
	for p in _buildings:
		for n in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var r: Vector2i = p + n
			if _roads.has(r) and r != _bike and not cand.has(r):
				cand.append(r)
				break
	cand.shuffle()
	_stops = cand.slice(0, B.BIKE_DELIVERIES)


func _bfs(from: Vector2i) -> Dictionary:
	var dist := {from: 0}
	var queue: Array = [from]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		for n in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var p: Vector2i = c + n
			if _roads.has(p) and not dist.has(p):
				dist[p] = dist[c] + 1
				queue.append(p)
	return dist


func _optimal() -> int:
	# giro più corto: prova tutti gli ordini di consegna (al massimo 4! = 24)
	var points: Array = [_bike] + _stops
	var d := {}
	for a in points:
		d[a] = _bfs(a)
	var best := 1 << 30
	for order in _permutations(_stops):
		var cur: Vector2i = _bike
		var tot := 0
		for s in order:
			tot += d[cur].get(s, 1000)
			cur = s
		best = mini(best, tot)
	return maxi(1, best)


static func _permutations(items: Array) -> Array:
	if items.size() <= 1:
		return [items.duplicate()]
	var out: Array = []
	for i in items.size():
		var rest := items.duplicate()
		var first = rest.pop_at(i)
		for p in _permutations(rest):
			out.append([first] + p)
	return out


func _cell_rect(p: Vector2i) -> Rect2:
	var g := grid_layout(_cols, _rows)
	return Rect2(g[0] + Vector2(p - _origin) * g[1], Vector2(g[1], g[1]))


func _cell_at(pos: Vector2) -> Vector2i:
	var g := grid_layout(_cols, _rows)
	var q: Vector2 = (pos - g[0]) / g[1]
	return Vector2i(floori(q.x), floori(q.y)) + _origin


func _try_move(pos: Vector2) -> void:
	if _end_wait >= 0.0:
		return
	var c := _cell_at(pos)
	var d := c - _bike
	if absi(d.x) + absi(d.y) != 1 or not _roads.has(c):
		return
	_bike = c
	_steps += 1
	_trail.append(c)
	if _stops.has(c):
		_done[c] = true
		if _done.size() == _stops.size():
			_end_wait = 0.0


func _on_press(pos: Vector2) -> void:
	_try_move(pos)


func _on_drag(pos: Vector2) -> void:
	_try_move(pos)


func _update(delta: float) -> void:
	if _end_wait >= 0.0:
		_end_wait += delta
		if _end_wait > 0.8:
			finish()


func _draw_game() -> void:
	for x in _cols:
		for y in _rows:
			var p := _origin + Vector2i(x, y)
			var r := _cell_rect(p)
			if _roads.has(p):
				draw_rect(r, Color(0.35, 0.35, 0.38))
			elif _buildings.has(p):
				draw_rect(r.grow(-r.size.x * 0.12), B2.BUILDINGS[_buildings[p]]["color"])
			else:
				draw_rect(r, Color(0.5, 0.72, 0.4))
	for i in range(1, _trail.size()):
		draw_line(_cell_rect(_trail[i - 1]).get_center(), _cell_rect(_trail[i]).get_center(), Color(1, 1, 0.4, 0.6), 4.0)
	for s in _stops:
		var r := _cell_rect(s)
		draw_rect(r.grow(-r.size.x * 0.2), Color(0.3, 0.9, 0.4) if _done.has(s) else Color(0.95, 0.4, 0.3))
	var br := _cell_rect(_bike)
	draw_circle(br.get_center(), br.size.x * 0.3, Color.WHITE)
	if _demo:
		draw_text_center(Vector2(area.get_center().x, area.position.y - 10), tr("Quartiere di prova: la tua città ha ancora poche strade"), 18)


func _status_text() -> String:
	return tr("Consegne %d/%d  -  Passi %d (minimo possibile %d)") % [_done.size(), _stops.size(), _steps, _best]


func _result() -> float:
	if _done.size() < _stops.size():
		return 0.5 * _done.size() / maxf(1.0, _stops.size())
	return float(_best) / maxf(1.0, _steps)


func _result_text() -> String:
	return tr("Consegne: %d su %d in %d passi (il giro più corto era di %d)") % [_done.size(), _stops.size(), _steps, _best]
