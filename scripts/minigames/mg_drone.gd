extends "res://scripts/minigames/mg_base.gd"
## Foto dal drone: due foto dall'alto del tuo primo quartiere.
## Nella foto di destra ci sono alcune differenze (un cittadino sul tetto,
## un'auto parcheggiata male, un edificio diverso...). Cliccale su una delle due foto.

const B2 = preload("res://scripts/balance.gd")
const N := 10

var _left := {}       # Vector2i -> {"type": String, "extra": String}
var _right := {}
var _diffs := {}      # Vector2i -> true
var _found := {}
var _misses := 0
var _end_wait := -1.0


func _setup() -> void:
	time_limit = B.DRONE_DURATION
	time_left = time_limit
	var e = Game.eco
	for x in N:
		for y in N:
			var p := Vector2i(x, y)
			_left[p] = {"type": e.type_at(p), "extra": ""}
	_right = {}
	for p in _left:
		_right[p] = _left[p].duplicate()
	var cells: Array = _left.keys()
	cells.shuffle()
	var types: Array = ["casa", "negozio", "segheria", "parco"]
	for p in cells:
		if _diffs.size() >= B.DRONE_DIFFERENCES:
			break
		var t: String = _left[p]["type"]
		var r: Dictionary = _right[p]
		if t == "strada":
			r["extra"] = "auto"              # auto parcheggiata male
		elif t == "":
			if rng.randf() < 0.5:
				r["extra"] = "auto"
			else:
				r["type"] = types[rng.randi_range(0, types.size() - 1)]
		else:
			match rng.randi_range(0, 2):
				0: r["extra"] = "persona"     # cittadino sul tetto
				1: r["type"] = ""             # edificio sparito
				2:
					var other: String = t
					while other == t:
						other = types[rng.randi_range(0, types.size() - 1)]
					r["type"] = other
		_diffs[p] = true


func _photo_rects() -> Array:
	var w := (area.size.x - 40) / 2.0
	return [Rect2(area.position, Vector2(w, area.size.y)), Rect2(area.position + Vector2(w + 40, 0), Vector2(w, area.size.y))]


func _on_press(pos: Vector2) -> void:
	if _end_wait >= 0.0:
		return
	for r in _photo_rects():
		if r.has_point(pos):
			var g := grid_layout(N, N, r)
			var q: Vector2 = (pos - g[0]) / g[1]
			var c := Vector2i(floori(q.x), floori(q.y))
			# accetta anche un clic sul lotto accanto
			for dx in range(-1, 2):
				for dy in range(-1, 2):
					var p := c + Vector2i(dx, dy)
					if _diffs.has(p) and not _found.has(p) and (dx == 0 and dy == 0 or not _diffs.has(c)):
						_found[p] = true
						if _found.size() == _diffs.size():
							_end_wait = 0.0
						return
			_misses += 1
			return


func _update(delta: float) -> void:
	if _end_wait >= 0.0:
		_end_wait += delta
		if _end_wait > 1.0:
			finish()


func _draw_photo(rect: Rect2, data: Dictionary) -> void:
	var g := grid_layout(N, N, rect)
	var cell: float = g[1]
	draw_rect(Rect2(g[0], Vector2(N, N) * cell), Color(0.5, 0.72, 0.4))
	for p in data:
		var r := Rect2(g[0] + Vector2(p) * cell, Vector2(cell, cell))
		var t: String = data[p]["type"]
		if t == "strada":
			draw_rect(r, Color(0.32, 0.32, 0.35))
		elif t != "":
			draw_rect(r.grow(-cell * 0.12), B2.BUILDINGS[t]["color"])
		match data[p]["extra"]:
			"persona":
				draw_circle(r.get_center(), cell * 0.15, Color(0.9, 0.2, 0.2))
			"auto":
				draw_rect(Rect2(r.position + Vector2(cell * 0.15, cell * 0.55), Vector2(cell * 0.6, cell * 0.3)), Color(0.2, 0.4, 0.95))
		if _found.has(p):
			draw_arc(r.get_center(), cell * 0.6, 0, TAU, 24, Color(1, 1, 0.2), 3.0)


func _draw_game() -> void:
	var rects := _photo_rects()
	_draw_photo(rects[0], _left)
	_draw_photo(rects[1], _right)


func _status_text() -> String:
	return tr("Differenze trovate %d/%d") % [_found.size(), _diffs.size()]


func _result() -> float:
	return float(_found.size()) / maxf(1.0, _diffs.size())


func _result_text() -> String:
	return tr("Differenze trovate: %d su %d") % [_found.size(), _diffs.size()]
