extends "res://scripts/minigames/mg_base.gd"
## Traffico all'incrocio: un clic (o Spazio) cambia il semaforo.
## Le auto col rosso si fermano prima della linea; se un'auto orizzontale e una
## verticale si trovano insieme nell'incrocio, si scontrano.

const CAR_LEN := 50.0
const CAR_W := 28.0
const GAP := 70.0          # distanza minima tra due auto in coda
const SPEED := 170.0
const HALF_ROAD := 45.0    # metà larghezza della strada

var _green_h := true
var _cars: Array = []      # {"h": bool, "s": float}  s = posizione del centro lungo la corsia
var _spawn_h := 0.5
var _spawn_v := 1.5
var _passed := 0
var _crashes := 0
var _flash := 0.0


func _setup() -> void:
	time_limit = B.TRAFFIC_DURATION
	time_left = time_limit


func _on_press(_pos: Vector2) -> void:
	_green_h = not _green_h


func _on_key(key: Key) -> void:
	if key == KEY_SPACE:
		_green_h = not _green_h


func _center() -> Vector2:
	return area.get_center()


func _lane_len(h: bool) -> float:
	return area.size.x if h else area.size.y


func _stop_s(h: bool) -> float:
	# posizione del centro dell'auto ferma davanti alla linea
	var c := _center()
	var line := (c.x - area.position.x) if h else (c.y - area.position.y)
	return line - HALF_ROAD - CAR_LEN / 2.0 - 4.0


func _car_pos(car: Dictionary) -> Vector2:
	var c := _center()
	if car["h"]:
		return Vector2(area.position.x + car["s"], c.y + HALF_ROAD / 2.0)
	return Vector2(c.x - HALF_ROAD / 2.0, area.position.y + car["s"])


func _in_crossing(car: Dictionary) -> bool:
	var p := _car_pos(car)
	var c := _center()
	return absf(p.x - c.x) < HALF_ROAD + CAR_LEN / 2.0 and absf(p.y - c.y) < HALF_ROAD + CAR_LEN / 2.0


func _update(delta: float) -> void:
	_flash = maxf(0.0, _flash - delta)
	_spawn_h -= delta
	_spawn_v -= delta
	if _spawn_h <= 0.0:
		_spawn_h = rng.randf_range(1.0, 2.2)
		_cars.append({"h": true, "s": -CAR_LEN})
	if _spawn_v <= 0.0:
		_spawn_v = rng.randf_range(1.0, 2.2)
		_cars.append({"h": false, "s": -CAR_LEN})

	for car in _cars:
		var h: bool = car["h"]
		var s: float = car["s"]
		var next := s + SPEED * delta
		# coda: non avvicinarsi troppo all'auto davanti
		for other in _cars:
			if other != car and other["h"] == h and other["s"] > s:
				next = minf(next, other["s"] - GAP)
		# rosso: fermarsi alla linea (se non l'ha già passata)
		var green := _green_h if h else not _green_h
		var stop := _stop_s(h)
		if not green and s <= stop:
			next = minf(next, stop)
		car["s"] = maxf(s, next)

	# scontri nell'incrocio
	var inside_h: Array = []
	var inside_v: Array = []
	for car in _cars:
		if _in_crossing(car):
			if car["h"]:
				inside_h.append(car)
			else:
				inside_v.append(car)
	for a in inside_h:
		for b in inside_v:
			if _car_pos(a).distance_to(_car_pos(b)) < CAR_LEN * 0.8 and _cars.has(a) and _cars.has(b):
				_crashes += 1
				_flash = 0.4
				_cars.erase(a)
				_cars.erase(b)

	# auto uscite dallo schermo
	for car in _cars.duplicate():
		if car["s"] > _lane_len(car["h"]) + CAR_LEN:
			_passed += 1
			_cars.erase(car)


func _draw_game() -> void:
	var c := _center()
	var road := Color(0.3, 0.3, 0.33)
	draw_rect(Rect2(area.position.x, c.y - HALF_ROAD, area.size.x, HALF_ROAD * 2), road)
	draw_rect(Rect2(c.x - HALF_ROAD, area.position.y, HALF_ROAD * 2, area.size.y), road)
	# linee di stop
	draw_rect(Rect2(c.x - HALF_ROAD - 6, c.y, 4, HALF_ROAD), Color.WHITE)
	draw_rect(Rect2(c.x - HALF_ROAD, c.y - HALF_ROAD - 6, HALF_ROAD, 4), Color.WHITE)
	# semafori
	var on := Color(0.2, 0.95, 0.3)
	var off := Color(0.95, 0.2, 0.2)
	draw_circle(c + Vector2(-HALF_ROAD - 30, HALF_ROAD + 30), 16, on if _green_h else off)
	draw_circle(c + Vector2(-HALF_ROAD - 30, -HALF_ROAD - 30), 16, off if _green_h else on)
	for car in _cars:
		var p := _car_pos(car)
		var sz := Vector2(CAR_LEN, CAR_W) if car["h"] else Vector2(CAR_W, CAR_LEN)
		draw_rect(Rect2(p - sz / 2.0, sz), Color(0.3, 0.6, 0.95) if car["h"] else Color(0.95, 0.75, 0.3))
	if _flash > 0.0:
		draw_rect(Rect2(c - Vector2(80, 80), Vector2(160, 160)), Color(1, 0.3, 0.2, _flash))
	draw_text_center(Vector2(c.x, area.end.y - 10), tr("Clic o Spazio: cambia semaforo"), 20)


func _status_text() -> String:
	return tr("Passate %d  -  Scontri %d") % [_passed, _crashes]


func _result() -> float:
	return float(_passed - _crashes * B.TRAFFIC_CRASH_PENALTY) / B.TRAFFIC_TARGET


func _result_text() -> String:
	return tr("Auto passate: %d, scontri: %d") % [_passed, _crashes]
