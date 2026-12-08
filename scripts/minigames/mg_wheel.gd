extends "res://scripts/minigames/mg_base.gd"
## Ruota della fiera: un giro, il premio dipende dallo spicchio su cui si ferma.

var _angle := 0.0
var _speed := 0.0
var _spun := false
var _wait := 0.0


func _on_press(_pos: Vector2) -> void:
	if not _spun:
		_spun = true
		_speed = rng.randf_range(9.0, 14.0)   # radianti al secondo


func _on_key(key: Key) -> void:
	if key == KEY_SPACE:
		_on_press(Vector2.ZERO)


func _update(delta: float) -> void:
	if not _spun:
		return
	if _speed > 0.0:
		_angle += _speed * delta
		_speed = maxf(0.0, _speed - 3.0 * delta)
	else:
		_wait += delta
		if _wait > 1.0:
			finish()


func _segment() -> int:
	# lo spicchio sotto la freccia in alto
	var n: int = B.WHEEL_PRIZES.size()
	var a := fposmod(-PI / 2.0 - _angle, TAU)
	return int(a / (TAU / n)) % n


func _draw_game() -> void:
	var c := area.get_center()
	var r := minf(area.size.x, area.size.y) * 0.4
	var n: int = B.WHEEL_PRIZES.size()
	for i in n:
		var a0 := _angle + i * TAU / n
		var a1 := a0 + TAU / n
		var pts := PackedVector2Array([c])
		for k in 17:
			var a := lerpf(a0, a1, k / 16.0)
			pts.append(c + Vector2(cos(a), sin(a)) * r)
		draw_colored_polygon(pts, Color.from_hsv(float(i) / n, 0.55, 0.9))
		var mid := (a0 + a1) / 2.0
		draw_text_center(c + Vector2(cos(mid), sin(mid)) * r * 0.65, "%d%%" % roundi(B.WHEEL_PRIZES[i] * 100), 24, Color.BLACK)
	# freccia in alto
	draw_colored_polygon(PackedVector2Array([c + Vector2(-18, -r - 30), c + Vector2(18, -r - 30), c + Vector2(0, -r + 10)]), Color.WHITE)
	if not _spun:
		draw_text_center(c + Vector2(0, r + 40), tr("Clicca (o Spazio) per girare"), 24)


func _status_text() -> String:
	return tr("Premio: %d%%") % roundi(B.WHEEL_PRIZES[_segment()] * 100) if _spun and _speed <= 0.0 else ""


func _result() -> float:
	return B.WHEEL_PRIZES[_segment()]


func _result_text() -> String:
	return tr("La ruota si è fermata sul %d%%") % roundi(_result() * 100)
