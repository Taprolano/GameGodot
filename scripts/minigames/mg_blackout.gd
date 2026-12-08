extends "res://scripts/minigames/mg_base.gd"
## Blackout: ogni tanto un cavo salta (diventa rosso e lampeggia).
## Cliccalo prima che scada il tempo, altrimenti quella casa resta al buio per un po'.

const COLS := 4
const ROWS := 3

var _fuse := {}      # Vector2i -> secondi rimasti prima del buio (solo cavi saltati)
var _dark := {}      # Vector2i -> secondi di buio rimasti
var _spawn := 1.0
var _fixed := 0
var _failed := 0


func _setup() -> void:
	time_limit = B.BLACKOUT_DURATION
	time_left = time_limit


func _cell_rect(p: Vector2i) -> Rect2:
	var g := grid_layout(COLS, ROWS)
	return Rect2(g[0] + Vector2(p) * g[1], Vector2(g[1], g[1])).grow(-10)


func _update(delta: float) -> void:
	_spawn -= delta
	if _spawn <= 0.0:
		var progress := 1.0 - time_left / time_limit
		_spawn = rng.randf_range(0.6, 1.3) * (1.0 - 0.4 * progress)
		var free_cells: Array = []
		for x in COLS:
			for y in ROWS:
				var p := Vector2i(x, y)
				if not _fuse.has(p) and not _dark.has(p):
					free_cells.append(p)
		if not free_cells.is_empty():
			_fuse[free_cells[rng.randi_range(0, free_cells.size() - 1)]] = B.BLACKOUT_FUSE
	for p in _fuse.keys():
		_fuse[p] -= delta
		if _fuse[p] <= 0.0:
			_fuse.erase(p)
			_dark[p] = 3.0
			_failed += 1
	for p in _dark.keys():
		_dark[p] -= delta
		if _dark[p] <= 0.0:
			_dark.erase(p)


func _on_press(pos: Vector2) -> void:
	for p in _fuse.keys():
		if _cell_rect(p).grow(15).has_point(pos):
			_fuse.erase(p)
			_fixed += 1
			return


func _draw_game() -> void:
	var blink := int(Time.get_ticks_msec() / 150) % 2 == 0
	for x in COLS:
		for y in ROWS:
			var p := Vector2i(x, y)
			var r := _cell_rect(p)
			var lit := not _dark.has(p)
			# casa
			draw_rect(r, Color(0.95, 0.8, 0.45) if lit else Color(0.2, 0.2, 0.25))
			var win := Color(1, 0.95, 0.5) if lit else Color(0.1, 0.1, 0.15)
			draw_rect(Rect2(r.position + r.size * Vector2(0.2, 0.25), r.size * 0.2), win)
			draw_rect(Rect2(r.position + r.size * Vector2(0.6, 0.25), r.size * 0.2), win)
			# cavo sul tetto
			var a := r.position + Vector2(r.size.x * 0.2, 0)
			var b := r.position + Vector2(r.size.x * 0.8, 0)
			if _fuse.has(p):
				var col := Color(1, 0.2, 0.2) if blink else Color(1, 0.6, 0.2)
				draw_line(a, a + Vector2(r.size.x * 0.25, -25), col, 6)
				draw_line(b, b + Vector2(-r.size.x * 0.25, -25), col, 6)
				draw_text_center(r.get_center() + Vector2(0, r.size.y * 0.25), "%.1f" % _fuse[p], 24, Color.WHITE)
			else:
				draw_line(a, b, Color(0.2, 0.2, 0.2), 6)


func _status_text() -> String:
	return tr("Ricollegati %d  -  Al buio %d") % [_fixed, _failed]


func _result() -> float:
	var ratio := float(_fixed) / maxf(1.0, _fixed + _failed)
	return ratio * minf(1.0, float(_fixed) / B.BLACKOUT_TARGET)


func _result_text() -> String:
	return tr("Cavi ricollegati: %d, case rimaste al buio: %d") % [_fixed, _failed]
