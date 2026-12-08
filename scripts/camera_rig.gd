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
			_target_dist = clampf(_target_dist * 0.9, MIN_DIST, MAX_DIST)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_target_dist = clampf(_target_dist * 1.1, MIN_DIST, MAX_DIST)
	elif event is InputEventMouseMotion and _dragging:
		_target_yaw -= (event as InputEventMouseMotion).relative.x * 0.3


func _process(delta: float) -> void:
	if Input.is_physical_key_pressed(KEY_Q):
		_target_yaw += ROTATE_SPEED * delta
	if Input.is_physical_key_pressed(KEY_E):
		_target_yaw -= ROTATE_SPEED * delta

	var move := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		move.y -= 1
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		move.y += 1
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		move.x -= 1
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		move.x += 1
	if move != Vector2.ZERO:
		# lo spostamento segue la rotazione della telecamera
		var dir := Vector3(move.x, 0, move.y).rotated(Vector3.UP, deg_to_rad(_yaw)).normalized()
		position += dir * PAN_SPEED * delta * (_dist / 20.0)
		position.x = clampf(position.x, -PAN_LIMIT, PAN_LIMIT)
		position.z = clampf(position.z, -PAN_LIMIT, PAN_LIMIT)

	# movimenti morbidi
	_yaw = lerpf(_yaw, _target_yaw, minf(1.0, delta * 10.0))
	_dist = lerpf(_dist, _target_dist, minf(1.0, delta * 10.0))
	_apply()


func _apply() -> void:
	rotation_degrees = Vector3(0, _yaw, 0)
	var pitch := deg_to_rad(PITCH_DEG)
	camera.position = Vector3(0, -sin(pitch) * _dist, cos(pitch) * _dist)
	camera.rotation = Vector3(pitch, 0, 0)
