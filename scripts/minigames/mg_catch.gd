extends "res://scripts/minigames/mg_base.gd"
## Raccolta veloce: guidi un furgoncino in basso e prendi quello che cade.
##  - pacco normale: CATCH_POINTS punti; pacco fragile: il doppio;
##  - sacco della spazzatura: da evitare (toglie CATCH_TRASH_PENALTY punti e azzera la serie).
## Prese di fila: ogni CATCH_STREAK_STEP prese il moltiplicatore sale di 1 (fino a CATCH_MULT_MAX).
## Un pacco che tocca terra azzera la serie.
## Comandi: il furgone segue il mouse (o il dito trascinato); frecce o A/D da tastiera.
## Città più grande = cadono più veloci e ci sono più sacchi.

enum Kind { PACK, FRAGILE, TRASH }

const ITEM := Vector2(64, 52)
const VAN := Vector2(170, 84)
const STREET := Color("#8E99A4")
const VAN_BODY := Color("#2272B8")
## Sprite dai modellini 3D (tools/models3d/blocks/sprite_minigiochi.py). Se un file manca
## si disegna come prima con le forme semplici.
const SPRITES := "res://assets/ui/minigames/catch/%s.png"
const KIND_SPRITE := {Kind.PACK: "pacco", Kind.FRAGILE: "pacco_fragile", Kind.TRASH: "sacco_spazzatura"}
var _tex_cache := {}

var _items: Array = []     # {"pos": Vector2 (angolo in alto a sinistra), "speed": float, "kind": Kind}
var _pops: Array = []      # scritte che salgono: {"pos", "text", "color", "life"}
var _spawn := 0.5
var _van_x := 0.0          # centro del furgone
var _target_x := 0.0
var _last_mouse := Vector2(-1, -1)
var _score := 0
var _caught := 0
var _missed := 0
var _streak := 0
var _level := 0.0


func _setup() -> void:
	time_limit = B.CATCH_DURATION
	time_left = time_limit
	_level = city_level()
	_van_x = area.get_center().x
	_target_x = _van_x


func _mult() -> int:
	return mini(B.CATCH_MULT_MAX, 1 + _streak / B.CATCH_STREAK_STEP)


func _van_rect() -> Rect2:
	return Rect2(Vector2(_van_x - VAN.x / 2.0, area.end.y - VAN.y - 14), VAN)


func _update(delta: float) -> void:
	var progress := 1.0 - time_left / time_limit
	# comandi: mouse che si muove, tasti tenuti premuti
	var m := get_local_mouse_position()
	if m != _last_mouse:
		if _last_mouse.x >= 0.0:
			_target_x = m.x
		_last_mouse = m
	var dir := 0.0
	if Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A):
		dir -= 1.0
	if Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D):
		dir += 1.0
	if dir != 0.0:
		_target_x = _van_x + dir * B.CATCH_VAN_SPEED * delta
	_target_x = clampf(_target_x, area.position.x + VAN.x / 2.0, area.end.x - VAN.x / 2.0)
	_van_x = move_toward(_van_x, _target_x, B.CATCH_VAN_SPEED * delta)
	# nuovi oggetti
	_spawn -= delta
	if _spawn <= 0.0:
		_spawn = B.CATCH_SPAWN_EVERY * (1.0 - 0.4 * progress)
		var trash_chance := lerpf(B.CATCH_TRASH_CHANCE, B.CATCH_TRASH_CHANCE_HARD, _level)
		var roll := rng.randf()
		var kind := Kind.PACK
		if roll < trash_chance:
			kind = Kind.TRASH
		elif roll < trash_chance + B.CATCH_FRAGILE_CHANCE:
			kind = Kind.FRAGILE
		var speed: float = B.CATCH_FALL_SPEED * lerpf(1.0, B.CATCH_HARD_SPEED_MULT, _level) \
				* (1.0 + 0.3 * progress) * rng.randf_range(0.85, 1.2)
		_items.append({"pos": Vector2(rng.randf_range(area.position.x, area.end.x - ITEM.x), area.position.y - ITEM.y),
			"speed": speed, "kind": kind})
	# caduta e prese
	var van := _van_rect()
	for it in _items.duplicate():
		var p: Vector2 = it["pos"]
		p.y += it["speed"] * delta
		it["pos"] = p
		var r := Rect2(p, ITEM)
		if r.end.y >= van.position.y and r.position.y < van.position.y + 20 \
				and r.end.x > van.position.x and r.position.x < van.end.x:
			_items.erase(it)
			_catch(it["kind"], r.get_center())
		elif r.end.y >= area.end.y:
			_items.erase(it)
			if it["kind"] != Kind.TRASH:
				_missed += 1
				_streak = 0
	for pop in _pops.duplicate():
		pop["life"] -= delta
		pop["pos"] += Vector2(0, -60 * delta)
		if pop["life"] <= 0.0:
			_pops.erase(pop)


func _catch(kind: Kind, at: Vector2) -> void:
	if kind == Kind.TRASH:
		_score = maxi(0, _score - B.CATCH_TRASH_PENALTY)
		_streak = 0
		_pops.append({"pos": at, "text": "-%d" % B.CATCH_TRASH_PENALTY, "color": Ui.NEG_TEXT, "life": 0.8})
		return
	var pts: int = B.CATCH_POINTS * (2 if kind == Kind.FRAGILE else 1) * _mult()
	_score += pts
	_caught += 1
	_streak += 1
	_pops.append({"pos": at, "text": "+%d" % pts, "color": Ui.POS_TEXT, "life": 0.8})


func _on_press(pos: Vector2) -> void:
	_target_x = pos.x


func _on_drag(pos: Vector2) -> void:
	_target_x = pos.x


# ---------------- disegno ----------------
func _tex(name: String) -> Texture2D:
	if not _tex_cache.has(name):
		var path := SPRITES % name
		_tex_cache[name] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _tex_cache[name]


func _draw_game() -> void:
	# strada in basso
	var road := _tex("strada")
	if road != null:
		var h := 28.0
		var w := road.get_width() * h / road.get_height()
		var x := area.position.x
		while x < area.end.x:
			var tw := minf(w, area.end.x - x)
			draw_texture_rect_region(road, Rect2(x, area.end.y - h, tw, h), Rect2(0, 0, road.get_width() * tw / w, road.get_height()))
			x += w
	else:
		draw_rect(Rect2(area.position.x, area.end.y - 14, area.size.x, 14), STREET)
	for it in _items:
		_draw_item(it["kind"], Rect2(it["pos"], ITEM))
	_draw_van(_van_rect())
	for pop in _pops:
		var a: float = clampf(pop["life"] / 0.8, 0.0, 1.0)
		draw_text_center(pop["pos"], pop["text"], 28, Color(pop["color"], a))


func _draw_item(kind: Kind, r: Rect2) -> void:
	var tex := _tex(KIND_SPRITE[kind])
	if tex != null:
		draw_texture_rect(tex, r, false)
		return
	var line := Ui.TEXT
	match kind:
		Kind.PACK:
			draw_rect(r, Color("#C98B4F"))
			draw_rect(Rect2(r.position + Vector2(r.size.x * 0.42, 0), Vector2(r.size.x * 0.16, r.size.y)), Color("#EBD3A6"))
			draw_rect(r, line, false, 2.0)
		Kind.FRAGILE:
			draw_rect(r, Color("#E8C79A"))
			draw_rect(Rect2(r.position + Vector2(0, r.size.y * 0.35), Vector2(r.size.x, r.size.y * 0.3)), Ui.NEG_FILL)
			draw_rect(r, line, false, 2.0)
			# bicchiere: il simbolo del fragile
			var c := r.get_center() + Vector2(0, -r.size.y * 0.02)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-9, -11), c + Vector2(9, -11), c + Vector2(3, 3), c + Vector2(-3, 3)]), Ui.WHITE)
			draw_line(c + Vector2(0, 3), c + Vector2(0, 10), Ui.WHITE, 3.0)
			draw_line(c + Vector2(-6, 11), c + Vector2(6, 11), Ui.WHITE, 3.0)
		Kind.TRASH:
			var c := r.get_center() + Vector2(0, 4)
			draw_circle(c, r.size.y * 0.46, Color("#3A4148"))
			draw_circle(c + Vector2(-8, -6), r.size.y * 0.12, Color("#59626B"))
			# nodo in cima
			draw_colored_polygon(PackedVector2Array([c + Vector2(-10, -r.size.y * 0.42), c + Vector2(10, -r.size.y * 0.42), c + Vector2(0, -r.size.y * 0.6)]), Color("#3A4148"))
			draw_line(c + Vector2(-8, -r.size.y * 0.62), c + Vector2(8, -r.size.y * 0.5), Ui.WARN, 3.0)


func _draw_van(r: Rect2) -> void:
	var body := Rect2(r.position + Vector2(0, r.size.y * 0.1), Vector2(r.size.x * 0.72, r.size.y * 0.65))
	var tex := _tex("furgoncino")
	if tex != null:
		draw_texture_rect(tex, r, false)
		if _mult() > 1:
			draw_text_center(body.get_center(), "x%d" % _mult(), 26, Ui.WHITE)
		return
	var cab := Rect2(Vector2(body.end.x, r.position.y + r.size.y * 0.3), Vector2(r.size.x * 0.28, r.size.y * 0.45))
	draw_rect(body, VAN_BODY)
	draw_rect(cab, VAN_BODY.darkened(0.15))
	draw_rect(Rect2(cab.position + Vector2(cab.size.x * 0.2, cab.size.y * 0.12), cab.size * Vector2(0.6, 0.4)), Color("#BFE3F5"))
	draw_rect(body, Ui.TEXT, false, 2.0)
	draw_rect(cab, Ui.TEXT, false, 2.0)
	# cassone aperto in alto: qui entrano i pacchi
	draw_rect(Rect2(body.position, Vector2(body.size.x, 8)), Ui.HIGHLIGHT)
	for wx in [r.size.x * 0.2, r.size.x * 0.8]:
		var wc := Vector2(r.position.x + wx, r.end.y - 10)
		draw_circle(wc, 13.0, Ui.TEXT)
		draw_circle(wc, 5.0, Color("#C9CED4"))
	if _mult() > 1:
		draw_text_center(body.get_center(), "x%d" % _mult(), 26, Ui.WHITE)


func _status_text() -> String:
	return tr("Punti %d  -  Serie x%d") % [_score, _mult()]


func _result() -> float:
	return float(_score) / B.CATCH_TARGET


func _result_text() -> String:
	return tr("Punti: %d, pacchi presi: %d, persi: %d") % [_score, _caught, _missed]
