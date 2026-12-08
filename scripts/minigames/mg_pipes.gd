extends "res://scripts/minigames/mg_base.gd"
## Collega i tubi: clicca un tubo per ruotarlo di 90 gradi.
## L'acqua entra da sinistra; porta l'acqua a tutte le case.
## La griglia è generata in modo che una soluzione esista sempre.

const N := 1
const E := 2
const S := 4
const W := 8
const DIRS := {N: Vector2i(0, -1), E: Vector2i(1, 0), S: Vector2i(0, 1), W: Vector2i(-1, 0)}
const OPP := {N: S, E: W, S: N, W: E}

var _size := 5
var _mask := {}        # Vector2i -> bit dei lati aperti
var _source := Vector2i.ZERO
var _targets: Array = []
var _wet := {}         # celle raggiunte dall'acqua
var _done_wait := -1.0


func _setup() -> void:
	time_limit = B.PIPES_DURATION
	time_left = time_limit
	_size = B.PIPES_SIZE
	_source = Vector2i(0, _size / 2)
	_generate()
	_flow()


static func _rot(m: int) -> int:
	return ((m << 1) | (m >> 3)) & 15


func _generate() -> void:
	# albero casuale che parte dalla sorgente e tocca tutte le celle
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
	# case: le celle più lontane con un solo tubo (estremità)
	var ends: Array = []
	for p in _mask:
		if p != _source and _bits(_mask[p]) == 1:
			ends.append(p)
	ends.shuffle()
	_targets = ends.slice(0, B.PIPES_TARGETS)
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


func _flow() -> void:
	_wet = {_source: true}
	var queue: Array = [_source]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		for bit in DIRS:
			if not (_mask[c] & bit):
				continue
			var n: Vector2i = c + DIRS[bit]
			if _mask.has(n) and not _wet.has(n) and (_mask[n] & OPP[bit]):
				_wet[n] = true
				queue.append(n)


func _connected() -> int:
	var c := 0
	for t in _targets:
		if _wet.has(t):
			c += 1
	return c


func _cell_rect(p: Vector2i) -> Rect2:
	var g := grid_layout(_size, _size)
	return Rect2(g[0] + Vector2(p) * g[1], Vector2(g[1], g[1]))


func _on_press(pos: Vector2) -> void:
	if _done_wait >= 0.0:
		return
	for p in _mask:
		if p != _source and _cell_rect(p).has_point(pos):
			_mask[p] = _rot(_mask[p])
			_flow()
			if _connected() == _targets.size():
				_done_wait = 0.0
			return


func _update(delta: float) -> void:
	if _done_wait >= 0.0:
		_done_wait += delta
		if _done_wait > 0.8:
			finish()


func _draw_game() -> void:
	for p in _mask:
		var r := _cell_rect(p)
		draw_rect(r.grow(-2), Color(0.22, 0.25, 0.3))
		var c := r.get_center()
		var col := Color(0.3, 0.7, 1.0) if _wet.has(p) else Color(0.6, 0.6, 0.6)
		var w := r.size.x * 0.22
		for bit in DIRS:
			if _mask[p] & bit:
				var d := Vector2(DIRS[bit])
				var end := c + d * r.size.x / 2.0
				draw_line(c, end, col, w)
		draw_circle(c, w / 2.0, col)
		if _targets.has(p):
			draw_rect(Rect2(c - Vector2(w, w), Vector2(w, w) * 2.0), Color(0.95, 0.75, 0.45) if not _wet.has(p) else Color(0.4, 0.9, 0.5))
	var sr := _cell_rect(_source)
	draw_rect(Rect2(sr.position.x - sr.size.x * 0.5, sr.get_center().y - 10, sr.size.x * 0.5, 20), Color(0.3, 0.7, 1.0))


func _status_text() -> String:
	return tr("Case con l'acqua %d/%d") % [_connected(), _targets.size()]


func _result() -> float:
	var frac := float(_connected()) / maxf(1.0, _targets.size())
	if _connected() == _targets.size():
		# finito prima: un po' di più
		return 0.7 + 0.3 * time_left / time_limit
	return frac * 0.7


func _result_text() -> String:
	return tr("Case collegate: %d su %d") % [_connected(), _targets.size()]
