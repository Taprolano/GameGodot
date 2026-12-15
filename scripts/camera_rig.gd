extends Node3D
## Telecamera con inclinazione fissa che ruota intorno alla città.
## Comandi: Q/E o tasto destro trascinato = ruota, rotellina = zoom,
## WASD o frecce = sposta la vista.

const PITCH_DEG := -50.0       # inclinazione fissa
const MIN_DIST := 6.0
const MAX_DIST := 32.0
const ROTATE_SPEED := 90.0     # gradi al secondo con Q/E
const PAN_SPEED := 10.0        # lotti al secondo
const PAN_LIMIT := 10.0        # quanto ci si può allontanare dal centro
const EDGE_PX := 12.0          # bordo dello schermo che sposta la vista (se attivo nelle opzioni)

var camera: Camera3D
var _yaw := 45.0
var _target_yaw := 45.0
var _dist := 20.0
var _target_dist := 20.0
var _dragging := false


func _ready() -> void:
	camera = Camera3D.new()
	camera.fov = 45.0
	add_child(camera)
	_apply()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_dragging = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_target_dist = clampf(_target_dist / _zoom_step(), MIN_DIST, MAX_DIST)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_target_dist = clampf(_target_dist * _zoom_step(), MIN_DIST, MAX_DIST)
	elif event is InputEventMouseMotion and _dragging:
		var dir_sign := 1.0 if Settings.cam_invert else -1.0
		_target_yaw += dir_sign * (event as InputEventMouseMotion).relative.x * 0.3 * _speed(Settings.cam_rotate)


## Moltiplicatore della velocità scelto nelle opzioni
func _speed(index: int) -> float:
	return Settings.CAM_SPEEDS[index]


## Uno scatto di rotellina: 10% di distanza a velocità normale
func _zoom_step() -> float:
	return 1.0 + 0.1 * _speed(Settings.cam_zoom)


func _process(delta: float) -> void:
	if Input.is_physical_key_pressed(KEY_Q):
		_target_yaw += ROTATE_SPEED * delta * _speed(Settings.cam_rotate)
	if Input.is_physical_key_pressed(KEY_E):
		_target_yaw -= ROTATE_SPEED * delta * _speed(Settings.cam_rotate)

	var move := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		move.y -= 1
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		move.y += 1
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		move.x -= 1
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		move.x += 1
	if Settings.edge_pan and move == Vector2.ZERO:
		move = _edge_move()
	if move != Vector2.ZERO:
		# lo spostamento segue la rotazione della telecamera
		var dir := Vector3(move.x, 0, move.y).rotated(Vector3.UP, deg_to_rad(_yaw)).normalized()
		position += dir * PAN_SPEED * delta * (_dist / 20.0) * _speed(Settings.cam_pan)
		position.x = clampf(position.x, -PAN_LIMIT, PAN_LIMIT)
		position.z = clampf(position.z, -PAN_LIMIT, PAN_LIMIT)

	# movimenti morbidi
	_yaw = lerpf(_yaw, _target_yaw, minf(1.0, delta * 10.0))
	_dist = lerpf(_dist, _target_dist, minf(1.0, delta * 10.0))
	_apply()


## Mouse vicino al bordo della finestra (entro EDGE_PX): la vista si sposta da quella parte.
## Solo con la finestra attiva e il mouse dentro, così non scappa quando si esce dalla finestra.
func _edge_move() -> Vector2:
	var vp := get_viewport()
	if not vp.get_window().has_focus():
		return Vector2.ZERO
	var r := vp.get_visible_rect()
	var m := vp.get_mouse_position()
	if not r.has_point(m):
		return Vector2.ZERO
	var out := Vector2.ZERO
	if m.x < r.position.x + EDGE_PX:
		out.x -= 1
	elif m.x > r.end.x - EDGE_PX:
		out.x += 1
	if m.y < r.position.y + EDGE_PX:
		out.y -= 1
	elif m.y > r.end.y - EDGE_PX:
		out.y += 1
	return out


func _apply() -> void:
	rotation_degrees = Vector3(0, _yaw, 0)
	var pitch := deg_to_rad(PITCH_DEG)
	camera.position = Vector3(0, -sin(pitch) * _dist, cos(pitch) * _dist)
	camera.rotation = Vector3(pitch, 0, 0)
