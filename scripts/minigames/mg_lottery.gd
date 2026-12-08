extends "res://scripts/minigames/mg_base.gd"
## Lotteria cittadina: gratta le 9 caselle (clic o trascinando).
## C'è sempre esattamente un simbolo ripetuto tre volte: è il premio,
## un bonus a tempo sulla produzione (valori in LOTTERY_PRIZES).

const WEIGHTS := {"Moneta": 40, "Casa": 30, "Stella": 20, "Corona": 10}

var _cells: Array = []      # simbolo di ogni casella
var _shown: Array = []      # casella scoperta?
var _win := ""
var _end_wait := -1.0


func _setup() -> void:
	_win = _weighted_pick()
	var pool: Array = [_win, _win, _win]
	# le altre 6 caselle: simboli diversi dal vincente, al massimo 2 per tipo
	var others: Array = []
	for s in B.LOTTERY_PRIZES:
		if s != _win:
			others.append(s)
			others.append(s)
	others.shuffle()
	pool.append_array(others.slice(0, 6))
	pool.shuffle()
	_cells = pool
	for i in 9:
		_shown.append(false)


func _weighted_pick() -> String:
	var total := 0
	for s in B.LOTTERY_PRIZES:
		total += WEIGHTS.get(s, 10)
	var r := rng.randi_range(1, total)
	for s in B.LOTTERY_PRIZES:
		r -= WEIGHTS.get(s, 10)
		if r <= 0:
			return s
	return B.LOTTERY_PRIZES.keys()[0]


func _cell_rect(i: int) -> Rect2:
	var g := grid_layout(3, 3)
	return Rect2(g[0] + Vector2(i % 3, i / 3) * g[1], Vector2(g[1], g[1])).grow(-8)


func _scratch(pos: Vector2) -> void:
	if _end_wait >= 0.0:
		return
	for i in 9:
		if not _shown[i] and _cell_rect(i).has_point(pos):
			_shown[i] = true
	if not _shown.has(false):
		_end_wait = 0.0


func _on_press(pos: Vector2) -> void:
	_scratch(pos)


func _on_drag(pos: Vector2) -> void:
	_scratch(pos)


func _quit() -> void:
	for i in 9:
		_shown[i] = true
	_end_wait = 0.0


func _update(delta: float) -> void:
	if _end_wait >= 0.0:
		_end_wait += delta
		if _end_wait > 1.2:
			var prize: Array = B.LOTTERY_PRIZES[_win]
			finish_boost(prize[0], prize[1], tr("Tre volte %s!") % tr(_win))


func _draw_game() -> void:
	for i in 9:
		var r := _cell_rect(i)
		if _shown[i]:
			var hit: bool = _cells[i] == _win and not _shown.has(false)
			draw_rect(r, Color(0.95, 0.9, 0.7) if not hit else Color(0.6, 0.95, 0.6))
			draw_text_center(r.get_center(), tr(_cells[i]), 30, Color.BLACK)
		else:
			draw_rect(r, Color(0.65, 0.65, 0.7))
			draw_text_center(r.get_center(), "?", 40, Color(0.4, 0.4, 0.45))


func _status_text() -> String:
	var n := 0
	for s in _shown:
		if s:
			n += 1
	return tr("Caselle grattate %d/9") % n
