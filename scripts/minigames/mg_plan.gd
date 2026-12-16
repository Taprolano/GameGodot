extends "res://scripts/minigames/mg_base.gd"
## Piano del quartiere: griglia PLAN_SIZE x PLAN_SIZE e 3 pezzi a forma di edificio
## (case, negozi o parchi) da mettere dove vuoi.
## Comandi: trascina un pezzo sulla griglia, oppure scegli un pezzo e poi clicca la griglia.
## R o il pulsante "Ruota" girano il pezzo scelto.
## Una riga o una colonna piena si svuota e dà PLAN_LINE_POINTS punti, il doppio se è tutta dello stesso tipo.
## Ogni casella messa vale 1 punto. La partita finisce quando nessun pezzo entra più o quando scade il tempo.
## Città più grande = più pezzi grandi.

const SHAPES := [
	[Vector2i(0, 0)],
	[Vector2i(0, 0), Vector2i(1, 0)],
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)],
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)],
	[Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)],
	[Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 2)],
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(1, 1)],
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)],
]
## Pezzi grandi, più frequenti nelle città grandi
const SHAPES_BIG := [
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0)],
	[Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2)],
	[Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2)],
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)],
]
enum Kind { HOUSE, SHOP, PARK }
const KIND_COLORS := [Color("#E8735A"), Color("#5FA8D3"), Color("#7BC67E")]
const EMPTY := Color("#E9DFC9")
const SPRITES := "res://assets/ui/minigames/plan/%s.png"
const LOT_SPRITES := ["lotto_casa", "lotto_negozio", "lotto_parco"]   # in ordine di Kind

var _n := 8
var _filled := {}          # Vector2i -> Kind
var _offer: Array = []     # 3 pezzi: {"cells": Array, "kind": Kind}
var _pick := 0
var _hover := Vector2i(-1, -1)
var _dragging := false
var _flash := {}           # celle appena svuotate -> secondi di lampeggio
var _score := 0
var _lines := 0
var _end_wait := -1.0
var _big_chance := 0.0
var _pops: Array = []      # {"pos", "text", "color", "life"}


func _setup() -> void:
	_n = B.PLAN_SIZE
	time_limit = B.PLAN_DURATION
	time_left = time_limit
	_big_chance = lerpf(B.PLAN_BIG_CHANCE, B.PLAN_BIG_CHANCE_HARD, city_level())
	for i in 3:
		_offer.append(_new_piece())


func _new_piece() -> Dictionary:
	var pool: Array = SHAPES_BIG if rng.randf() < _big_chance else SHAPES
	var cells: Array = pool[rng.randi_range(0, pool.size() - 1)].duplicate()
	for i in rng.randi_range(0, 3):
		cells = _rotate(cells)
	return {"cells": cells, "kind": rng.randi_range(0, 2)}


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


static func _size_of(cells: Array) -> Vector2i:
	var s := Vector2i.ZERO
	for c in cells:
		s = Vector2i(maxi(s.x, c.x + 1), maxi(s.y, c.y + 1))
	return s


## Casella dove va l'angolo in alto a sinistra del pezzo, se il suo centro è sotto il puntatore
func _anchor(cells: Array, under: Vector2i) -> Vector2i:
	var s := _size_of(cells)
	return under - Vector2i((s.x - 1) / 2, (s.y - 1) / 2)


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


# ---------------- disposizione ----------------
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


# ---------------- comandi ----------------
func _on_press(pos: Vector2) -> void:
	if _end_wait >= 0.0:
		return
	for i in 3:
		if _offer_rect(i).has_point(pos):
			_pick = i
			_dragging = true
			return
	if _rotate_rect().has_point(pos):
		_offer[_pick]["cells"] = _rotate(_offer[_pick]["cells"])
		return
	_hover = _cell_at(pos)
	_place(_hover)


func _on_drag(pos: Vector2) -> void:
	_hover = _cell_at(pos)


func _on_release(pos: Vector2) -> void:
	if _dragging:
		_dragging = false
		if _board_rect().has_point(pos):
			_place(_cell_at(pos))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_hover = _cell_at((event as InputEventMouseMotion).position)
	super(event)


func _on_key(key: Key) -> void:
	if key == KEY_R:
		_offer[_pick]["cells"] = _rotate(_offer[_pick]["cells"])


func _place(under: Vector2i) -> void:
	if _end_wait >= 0.0:
		return
	var piece: Dictionary = _offer[_pick]
	var at := _anchor(piece["cells"], under)
	if not _fits(piece["cells"], at):
		return
	for c in piece["cells"]:
		_filled[at + c] = piece["kind"]
	_score += piece["cells"].size()
	_offer[_pick] = _new_piece()
	_clear_lines()
	if not _any_fits():
		_end_wait = 0.0


## Svuota righe e colonne piene (contate insieme, così un incrocio vale per entrambe)
func _clear_lines() -> void:
	var full: Array = []   # [celle]
	for i in _n:
		var row: Array = []
		var col: Array = []
		for j in _n:
			row.append(Vector2i(j, i))
			col.append(Vector2i(i, j))
		for line in [row, col]:
			var ok := true
			for p in line:
				if not _filled.has(p):
					ok = false
					break
			if ok:
				full.append(line)
	var g := grid_layout(_n, _n, _board_rect())
	for line in full:
		var same := true
		for p in line:
			if _filled[p] != _filled[line[0]]:
				same = false
				break
		var pts: int = B.PLAN_LINE_POINTS * (2 if same else 1)
		_score += pts
		_lines += 1
		var mid: Vector2i = line[_n / 2]
		_pops.append({"pos": g[0] + (Vector2(mid) + Vector2(0.5, 0.5)) * g[1],
			"text": ("+%d " % pts) + (tr("stesso tipo x2") if same else ""), "color": Ui.POS_TEXT, "life": 1.0})
	for line in full:
		for p in line:
			_filled.erase(p)
			_flash[p] = 0.3


func _update(delta: float) -> void:
	for p in _flash.keys():
		_flash[p] -= delta
		if _flash[p] <= 0.0:
			_flash.erase(p)
	for pop in _pops.duplicate():
		pop["life"] -= delta
		pop["pos"] += Vector2(0, -50 * delta)
		if pop["life"] <= 0.0:
			_pops.erase(pop)
	if _end_wait >= 0.0:
		_end_wait += delta
		if _end_wait > 0.8:
			finish()


# ---------------- disegno ----------------
var _tex_cache := {}


## Sprite renderizzato dai modellini 3D (null se manca: si usa il disegno semplice)
func _tex(name: String) -> Texture2D:
	if not _tex_cache.has(name):
		var path := SPRITES % name
		_tex_cache[name] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _tex_cache[name]


func _draw_game() -> void:
	var g := grid_layout(_n, _n, _board_rect())
	var cell: float = g[1]
	draw_rect(Rect2(g[0], Vector2(_n, _n) * cell).grow(6), Ui.PANEL_BORDER)
	for x in _n:
		for y in _n:
			var p := Vector2i(x, y)
			var r := Rect2(g[0] + Vector2(p) * cell, Vector2(cell, cell))
			if _filled.has(p):
				_draw_lot(r, _filled[p])
			elif _tex("cella_vuota"):
				draw_texture_rect(_tex("cella_vuota"), r.grow(-2), false)
			else:
				draw_rect(r.grow(-2), EMPTY)
			if _flash.has(p):
				draw_rect(r.grow(-2), Color(1, 1, 1, _flash[p] / 0.3))
	# anteprima sotto il puntatore
	var s: Dictionary = _offer[_pick]
	var at := _anchor(s["cells"], _hover)
	var ok := _fits(s["cells"], at)
	for c in s["cells"]:
		var p: Vector2i = at + c
		if p.x >= 0 and p.y >= 0 and p.x < _n and p.y < _n:
			var col: Color = KIND_COLORS[s["kind"]] if ok else Ui.NEG_FILL
			draw_rect(Rect2(g[0] + Vector2(p) * cell, Vector2(cell, cell)).grow(-6), Color(col, 0.5))
	# pezzi da scegliere
	for i in 3:
		var r := _offer_rect(i)
		draw_rect(r, Ui.SELECTED_BG if i == _pick else Ui.PANEL)
		draw_rect(r, Ui.PRIMARY if i == _pick else Ui.PANEL_BORDER, false, 3.0 if i == _pick else 2.0)
		var cells: Array = _offer[i]["cells"]
		var sz := _size_of(cells)
		var small := minf((r.size.x - 20) / 5.0, (r.size.y - 20) / 5.0)
		var origin := r.get_center() - Vector2(sz) * small / 2.0
		for c in cells:
			_draw_lot(Rect2(origin + Vector2(c) * small, Vector2(small, small)), _offer[i]["kind"])
	var rr := _rotate_rect()
	draw_rect(rr, Ui.PRIMARY)
	draw_text_center(rr.get_center(), tr("Ruota (R)"), 22, Ui.WHITE)
	for pop in _pops:
		draw_text_center(pop["pos"], pop["text"], 26, Color(pop["color"], clampf(pop["life"], 0.0, 1.0)))


## Un lotto: colore del tipo e un segno (tetto per le case, tenda a strisce per i negozi, albero per i parchi)
func _draw_lot(r: Rect2, kind: int) -> void:
	var col: Color = KIND_COLORS[kind]
	var b := r.grow(-2)
	var t := _tex(LOT_SPRITES[kind])
	if t:
		draw_texture_rect(t, b, false)
		return
	draw_rect(b, col)
	var c := b.get_center()
	var s := b.size.x
	match kind:
		Kind.HOUSE:
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.3, 0), c + Vector2(0, -s * 0.28), c + Vector2(s * 0.3, 0)]), col.darkened(0.3))
			draw_rect(Rect2(c + Vector2(-s * 0.2, 0), Vector2(s * 0.4, s * 0.25)), col.lightened(0.35))
		Kind.SHOP:
			for i in 3:
				draw_rect(Rect2(c + Vector2(-s * 0.3 + i * s * 0.2, -s * 0.2), Vector2(s * 0.1, s * 0.16)), Ui.WHITE)
			draw_rect(Rect2(c + Vector2(-s * 0.25, s * 0.02), Vector2(s * 0.5, s * 0.2)), col.lightened(0.35))
		Kind.PARK:
			draw_circle(c + Vector2(0, -s * 0.06), s * 0.2, col.darkened(0.3))
			draw_rect(Rect2(c + Vector2(-s * 0.03, s * 0.1), Vector2(s * 0.06, s * 0.15)), Color("#8A5A3C"))
	draw_rect(b, col.darkened(0.35), false, 1.5)


func _status_text() -> String:
	return tr("Punti %d  -  Righe e colonne %d") % [_score, _lines]


func _result() -> float:
	return float(_score) / B.PLAN_TARGET


func _result_text() -> String:
	return tr("Punti: %d, righe e colonne svuotate: %d") % [_score, _lines]
