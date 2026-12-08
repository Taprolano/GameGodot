extends "res://scripts/minigames/mg_base.gd"
## Piano del quartiere: scegli una delle tre forme a destra, poi clicca un lotto
## della griglia per piazzarla (la casella in alto a sinistra della forma va lì).
## R o il pulsante "Ruota" la girano. Riempi più caselle che puoi.

const SHAPES := [
	[Vector2i(0, 0)],
	[Vector2i(0, 0), Vector2i(1, 0)],
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)],
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)],
	[Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)],
	[Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 2)],
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(1, 1)],
]
const COLORS := [Color(0.98, 0.78, 0.45), Color(0.45, 0.7, 0.98), Color(0.7, 0.5, 0.32), Color(0.35, 0.8, 0.4), Color(0.85, 0.85, 0.3)]

var _n := 6
var _filled := {}          # Vector2i -> colore
var _offer: Array = []     # 3 forme: {"cells": Array, "color": Color}
var _pick := 0
var _hover := Vector2i(-1, -1)
var _end_wait := -1.0


func _setup() -> void:
	_n = B.PLAN_SIZE
	time_limit = B.PLAN_DURATION
	time_left = time_limit
	for i in 3:
		_offer.append(_new_shape())


func _new_shape() -> Dictionary:
	var cells: Array = SHAPES[rng.randi_range(0, SHAPES.size() - 1)].duplicate()
	for i in rng.randi_range(0, 3):
		cells = _rotate(cells)
	return {"cells": cells, "color": COLORS[rng.randi_range(0, COLORS.size() - 1)]}


static func _rotate(cells: Array) -> Array:
	# 90 gradi, poi riporta tutto a partire da (0, 0)
	var out: Array = []
	var minx := 99
	var miny := 99
	for c in cells:
		var r := Vector2i(-c.y, c.x)
		out.append(r)
		minx = mini(minx, r.x)
		miny = mini(miny, r.y)
	for i in out.size():
		out[i] = out[i] - Vector2i(minx, miny)
	return out


func _fits(cells: Array, at: Vector2i) -> bool:
	for c in cells:
		var p: Vector2i = at + c
		if p.x < 0 or p.y < 0 or p.x >= _n or p.y >= _n or _filled.has(p):
			return false
	return true


func _any_fits() -> bool:
	for s in _offer:
		var cells: Array = s["cells"]
		for r in 4:
			for x in _n:
				for y in _n:
					if _fits(cells, Vector2i(x, y)):
						return true
			cells = _rotate(cells)
	return false


func _board_rect() -> Rect2:
	return Rect2(area.position, Vector2(area.size.x * 0.65, area.size.y))


func _offer_rect(i: int) -> Rect2:
	var x0 := area.position.x + area.size.x * 0.7
	var h := area.size.y / 4.0
	return Rect2(x0, area.position.y + i * h, area.size.x * 0.3, h - 10)


func _rotate_rect() -> Rect2:
	var r := _offer_rect(3)
	return Rect2(r.position + Vector2(0, r.size.y * 0.3), Vector2(r.size.x, r.size.y * 0.5))


func _cell_at(pos: Vector2) -> Vector2i:
	var g := grid_layout(_n, _n, _board_rect())
	var p: Vector2 = (pos - g[0]) / g[1]
	return Vector2i(floori(p.x), floori(p.y))


func _on_press(pos: Vector2) -> void:
	if _end_wait >= 0.0:
		return
	for i in 3:
		if _offer_rect(i).has_point(pos):
			_pick = i
			return
	if _rotate_rect().has_point(pos):
		_offer[_pick]["cells"] = _rotate(_offer[_pick]["cells"])
		return
	var c := _cell_at(pos)
	var s: Dictionary = _offer[_pick]
	if _fits(s["cells"], c):
		for cell in s["cells"]:
			_filled[c + cell] = s["color"]
		_offer[_pick] = _new_shape()
		if _filled.size() == _n * _n or not _any_fits():
			_end_wait = 0.0


func _on_drag(pos: Vector2) -> void:
	_hover = _cell_at(pos)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_hover = _cell_at((event as InputEventMouseMotion).position)
	super(event)


func _on_key(key: Key) -> void:
	if key == KEY_R:
		_offer[_pick]["cells"] = _rotate(_offer[_pick]["cells"])


func _update(delta: float) -> void:
	if _end_wait >= 0.0:
		_end_wait += delta
		if _end_wait > 0.8:
			finish()


func _draw_game() -> void:
	var g := grid_layout(_n, _n, _board_rect())
	var cell: float = g[1]
	for x in _n:
		for y in _n:
			var p := Vector2i(x, y)
			var r := Rect2(g[0] + Vector2(p) * cell, Vector2(cell, cell))
			draw_rect(r.grow(-2), _filled.get(p, Color(0.22, 0.25, 0.3)))
	# anteprima sotto il mouse
	var s: Dictionary = _offer[_pick]
	var ok := _fits(s["cells"], _hover)
	for c in s["cells"]:
		var p: Vector2i = _hover + c
		if p.x >= 0 and p.y >= 0 and p.x < _n and p.y < _n:
			var col: Color = s["color"] if ok else Color(1, 0.3, 0.3)
			draw_rect(Rect2(g[0] + Vector2(p) * cell, Vector2(cell, cell)).grow(-6), Color(col.r, col.g, col.b, 0.5))
	# forme da scegliere
	for i in 3:
		var r := _offer_rect(i)
		draw_rect(r, Color(0.25, 0.28, 0.35) if i != _pick else Color(0.35, 0.4, 0.5))
		if i == _pick:
			draw_rect(r, Color.WHITE, false, 3.0)
		var small := minf(r.size.x, r.size.y) / 4.0
		for c in _offer[i]["cells"]:
			draw_rect(Rect2(r.position + Vector2(10, 10) + Vector2(c) * small, Vector2(small, small)).grow(-1), _offer[i]["color"])
	var rr := _rotate_rect()
	draw_rect(rr, Color(0.3, 0.35, 0.45))
	draw_text_center(rr.get_center(), tr("Ruota (R)"), 22)


func _status_text() -> String:
	return tr("Lotti riempiti %d/%d") % [_filled.size(), _n * _n]


func _result() -> float:
	return float(_filled.size()) / (_n * _n)


func _result_text() -> String:
	return tr("Lotti riempiti: %d su %d") % [_filled.size(), _n * _n]
