extends "res://scripts/minigames/mg_base.gd"
## Tre in fila al mercato: clicca una merce e poi una vicina per scambiarle.
## Se si allineano 3 o più merci uguali spariscono e ne cadono altre.
## Hai un numero limitato di mosse (le mosse che non allineano niente non contano).

const NAMES := ["Mele", "Pane", "Formaggio", "Pesce", "Fiori"]
const COLORS := [Color(0.9, 0.25, 0.25), Color(0.9, 0.7, 0.35), Color(0.95, 0.9, 0.4), Color(0.4, 0.6, 0.95), Color(0.85, 0.45, 0.85)]

var _n := 7
var _kinds := 5
var _board := {}           # Vector2i -> tipo di merce
var _sel := Vector2i(-1, -1)
var _moves := 0
var _cleared := 0
var _end_wait := -1.0


func _setup() -> void:
	_n = B.MARKET_SIZE
	_kinds = mini(B.MARKET_KINDS, NAMES.size())
	_moves = B.MARKET_MOVES
	time_limit = 90.0  # sicurezza: se non restano scambi possibili la partita finisce comunque
	time_left = time_limit
	for x in _n:
		for y in _n:
			var p := Vector2i(x, y)
			# niente tris già fatti all'inizio
			var k := rng.randi_range(0, _kinds - 1)
			while (x >= 2 and _board[Vector2i(x - 1, y)] == k and _board[Vector2i(x - 2, y)] == k) \
					or (y >= 2 and _board[Vector2i(x, y - 1)] == k and _board[Vector2i(x, y - 2)] == k):
				k = rng.randi_range(0, _kinds - 1)
			_board[p] = k


func _find_matches() -> Dictionary:
	var hits := {}
	for y in _n:
		var run := 1
		for x in range(1, _n + 1):
			if x < _n and _board[Vector2i(x, y)] >= 0 and _board[Vector2i(x, y)] == _board[Vector2i(x - 1, y)]:
				run += 1
			else:
				if run >= 3:
					for k in run:
						hits[Vector2i(x - 1 - k, y)] = true
				run = 1
	for x in _n:
		var run := 1
		for y in range(1, _n + 1):
			if y < _n and _board[Vector2i(x, y)] >= 0 and _board[Vector2i(x, y)] == _board[Vector2i(x, y - 1)]:
				run += 1
			else:
				if run >= 3:
					for k in run:
						hits[Vector2i(x, y - 1 - k)] = true
				run = 1
	return hits


func _resolve() -> void:
	# toglie i tris, fa cadere le merci e riempie dall'alto, finché ci sono tris
	var hits := _find_matches()
	while not hits.is_empty():
		_cleared += hits.size()
		for p in hits:
			_board[p] = -1
		for x in _n:
			var write := _n - 1
			for y in range(_n - 1, -1, -1):
				var v: int = _board[Vector2i(x, y)]
				if v >= 0:
					_board[Vector2i(x, write)] = v
					write -= 1
			for y in range(write, -1, -1):
				_board[Vector2i(x, y)] = rng.randi_range(0, _kinds - 1)
		hits = _find_matches()


func _swap(a: Vector2i, b: Vector2i) -> void:
	var t: int = _board[a]
	_board[a] = _board[b]
	_board[b] = t


func _cell_at(pos: Vector2) -> Vector2i:
	var g := grid_layout(_n, _n)
	var p: Vector2 = (pos - g[0]) / g[1]
	var c := Vector2i(floori(p.x), floori(p.y))
	return c if _board.has(c) else Vector2i(-1, -1)


func _on_press(pos: Vector2) -> void:
	if _end_wait >= 0.0:
		return
	var c := _cell_at(pos)
	if c == Vector2i(-1, -1):
		return
	if _sel == Vector2i(-1, -1):
		_sel = c
		return
	var d := c - _sel
	if absi(d.x) + absi(d.y) == 1:
		_swap(_sel, c)
		if _find_matches().is_empty():
			_swap(_sel, c)   # nessun tris: si torna indietro, la mossa non conta
		else:
			_moves -= 1
			_resolve()
			if _moves <= 0:
				_end_wait = 0.0
		_sel = Vector2i(-1, -1)
	else:
		_sel = c


func _update(delta: float) -> void:
	if _end_wait >= 0.0:
		_end_wait += delta
		if _end_wait > 0.8:
			finish()


func _draw_game() -> void:
	var g := grid_layout(_n, _n)
	var cell: float = g[1]
	for p in _board:
		var r := Rect2(g[0] + Vector2(p) * cell, Vector2(cell, cell))
		draw_rect(r.grow(-2), Color(0.2, 0.22, 0.28))
		var k: int = _board[p]
		if k >= 0:
			draw_circle(r.get_center(), cell * 0.38, COLORS[k])
			draw_text_center(r.get_center(), tr(NAMES[k]).substr(0, 1), int(cell * 0.4), Color.BLACK)
		if p == _sel:
			draw_rect(r.grow(-2), Color.WHITE, false, 4.0)


func _status_text() -> String:
	return tr("Mosse %d  -  Merci vendute %d") % [_moves, _cleared]


func _result() -> float:
	return float(_cleared) / B.MARKET_TARGET


func _result_text() -> String:
	return tr("Merci vendute: %d") % _cleared
