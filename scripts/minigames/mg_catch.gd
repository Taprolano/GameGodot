extends "res://scripts/minigames/mg_base.gd"
## Raccolta veloce: prendi i pacchi che cadono prima che tocchino terra.
## Il clic vale anche un po' fuori dal pacco (MINIGAME_HIT_MARGIN).

const PACK := Vector2(80, 60)

var _packs: Array = []   # {"pos": Vector2, "speed": float}
var _spawn := 0.0
var _score := 0
var _missed := 0


func _setup() -> void:
	time_limit = B.MINIGAME_DURATION
	time_left = time_limit


func _update(delta: float) -> void:
	_spawn -= delta
	if _spawn <= 0.0:
		var progress := 1.0 - time_left / time_limit
		_spawn = B.MINIGAME_SPAWN_EVERY * (1.0 - 0.4 * progress)  # più veloce verso la fine
		_packs.append({"pos": Vector2(rng.randf_range(area.position.x, area.end.x - PACK.x), area.position.y - PACK.y),
			"speed": B.MINIGAME_FALL_SPEED * rng.randf_range(0.8, 1.4)})
	for p in _packs.duplicate():
		var pp: Vector2 = p["pos"]
		pp.y += p["speed"] * delta
		p["pos"] = pp
		if pp.y + PACK.y >= area.end.y:
			_missed += 1
			_packs.erase(p)


func _on_press(pos: Vector2) -> void:
	var best = null
	var best_d := INF
	for p in _packs:
		var r := Rect2(p["pos"], PACK).grow(B.MINIGAME_HIT_MARGIN)
		if r.has_point(pos):
			var d: float = (p["pos"] + PACK / 2.0).distance_to(pos)
			if d < best_d:
				best_d = d
				best = p
	if best != null:
		_score += 1
		_packs.erase(best)


func _draw_game() -> void:
	draw_rect(Rect2(area.position.x, area.end.y - 8, area.size.x, 8), Color(0.4, 0.35, 0.3))
	for p in _packs:
		var pos: Vector2 = p["pos"]
		draw_rect(Rect2(pos, PACK), Color(0.8, 0.55, 0.3))
		draw_rect(Rect2(pos + Vector2(34, 0), Vector2(12, PACK.y)), Color(0.95, 0.85, 0.6))


func _status_text() -> String:
	return tr("Presi %d  -  Persi %d") % [_score, _missed]


func _result() -> float:
	return float(_score) / B.MINIGAME_TARGET_SCORE


func _result_text() -> String:
	return tr("Pacchi presi: %d") % _score
