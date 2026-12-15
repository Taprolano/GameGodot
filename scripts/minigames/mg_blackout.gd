extends "res://scripts/minigames/mg_base.gd"
## Blackout: il quartiere visto dall'alto, con la centrale a sinistra e i cavi che vanno alle case.
## Tre tipi di guasto, ognuno con il suo tempo:
##  - cavo staccato: un clic sulla casa;
##  - trasformatore bruciato: tieni premuto sulla casa per BLACKOUT_HOLD secondi;
##  - guasto alla centrale: premi i 3 interruttori nell'ordine 1, 2, 3 (un errore fa ripartire da 1).
## Se il tempo finisce la casa si spegne (la centrale ne spegne BLACKOUT_PLANT_HOUSES).
## Prima metà della partita un guasto alla volta, dalla metà anche due insieme.
## Città più grande = tempi e pause più corti.

const COLS := 4
const ROWS := 3
enum Kind { CABLE, TRANSFORMER }

## Colori dei tetti, uno per colonna, per avere un quartiere colorato
const ROOFS := [Color("#E8735A"), Color("#5FA8D3"), Color("#F2B233"), Color("#7BC67E")]
const STREET := Color("#B9C3CC")
const CABLE_COL := Color("#2B3440")
const GRASS := Color("#BFE3C0")
## Sprite dai modellini 3D (tools/models3d/blocks/sprite_minigiochi.py). Se un file manca
## si disegna come prima con le forme semplici.
const SPRITES := "res://assets/ui/minigames/blackout/%s.png"
const ROOF_NAMES := ["rosso", "azzurro", "giallo", "verde"]
var _tex_cache := {}


func _tex(name: String) -> Texture2D:
	if not _tex_cache.has(name):
		var path := SPRITES % name
		_tex_cache[name] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _tex_cache[name]


## Disegna la texture dentro r, mantenendo le proporzioni, centrata
func _draw_fit(tex: Texture2D, r: Rect2) -> void:
	var k := minf(r.size.x / tex.get_width(), r.size.y / tex.get_height())
	var sz := Vector2(tex.get_width(), tex.get_height()) * k
	draw_texture_rect(tex, Rect2(r.get_center() - sz / 2.0, sz), false)

var _faults := {}     # Vector2i -> {"kind": Kind, "left": secondi, "max": secondi}
var _plant := {}      # vuoto oppure {"left", "max", "step"} (step = prossimo interruttore, 0-2)
var _dark := {}       # Vector2i -> secondi di buio rimasti
var _spawn := 1.0
var _fixed := 0
var _failed := 0
var _hold_house := Vector2i(-1, -1)
var _hold_time := 0.0
var _wrong := 0.0     # lampeggio rosso dopo un interruttore sbagliato
var _speed := 1.0     # moltiplicatore di tempi e pause (1 = città piccola)


func _setup() -> void:
	time_limit = B.BLACKOUT_DURATION
	time_left = time_limit
	_speed = lerpf(1.0, B.BLACKOUT_HARD_MULT, city_level())


# ---------------- disposizione ----------------
func _plant_rect() -> Rect2:
	return Rect2(area.position, Vector2(area.size.x * 0.24, area.size.y))


func _houses_region() -> Rect2:
	return Rect2(area.position + Vector2(area.size.x * 0.32, 0), Vector2(area.size.x * 0.68, area.size.y))


func _cell(p: Vector2i) -> Rect2:
	var g := grid_layout(COLS, ROWS, _houses_region())
	return Rect2(g[0] + Vector2(p) * g[1], Vector2(g[1], g[1]))


func _house_rect(p: Vector2i) -> Rect2:
	var c := _cell(p)
	return Rect2(c.position + c.size * Vector2(0.2, 0.32), c.size * Vector2(0.6, 0.56))


## Punto del palo sulla strada, da cui scende il cavo verso la casa
func _pole(p: Vector2i) -> Vector2:
	var c := _cell(p)
	return Vector2(c.get_center().x, c.position.y + c.size.y * 0.14)


func _switch_rect(i: int) -> Rect2:
	var r := _plant_rect()
	var w := (r.size.x - 40.0) / 3.0
	var h := minf(w * 1.1, r.size.y * 0.25)
	return Rect2(r.position + Vector2(10.0 + i * (w + 10.0), r.size.y - h - 10.0), Vector2(w, h))


# ---------------- logica ----------------
func _active() -> int:
	return _faults.size() + (0 if _plant.is_empty() else 1)


func _update(delta: float) -> void:
	var progress := 1.0 - time_left / time_limit
	var max_active := 1 if progress < 0.5 else 2
	if _active() < max_active:
		_spawn -= delta
		if _spawn <= 0.0:
			_new_fault()
			_spawn = rng.randf_range(B.BLACKOUT_GAP_MIN, B.BLACKOUT_GAP_MAX) * _speed
	# tempo dei guasti alle case
	for p in _faults.keys():
		_faults[p]["left"] -= delta
		if _faults[p]["left"] <= 0.0:
			_faults.erase(p)
			_dark[p] = B.BLACKOUT_DARK_TIME
			_failed += 1
			if p == _hold_house:
				_hold_house = Vector2i(-1, -1)
	# trasformatore tenuto premuto
	if _faults.has(_hold_house):
		_hold_time += delta
		if _hold_time >= B.BLACKOUT_HOLD:
			_faults.erase(_hold_house)
			_hold_house = Vector2i(-1, -1)
			_fixed += 1
	# guasto alla centrale
	if not _plant.is_empty():
		_plant["left"] -= delta
		if _plant["left"] <= 0.0:
			_plant = {}
			var lit := _lit_houses()
			for i in mini(B.BLACKOUT_PLANT_HOUSES, lit.size()):
				var k := rng.randi_range(0, lit.size() - 1)
				var p: Vector2i = lit[k]
				lit.remove_at(k)
				_faults.erase(p)
				_dark[p] = B.BLACKOUT_DARK_TIME
				_failed += 1
	_wrong = maxf(0.0, _wrong - delta)
	for p in _dark.keys():
		_dark[p] -= delta
		if _dark[p] <= 0.0:
			_dark.erase(p)


func _lit_houses() -> Array:
	var out: Array = []
	for x in COLS:
		for y in ROWS:
			var p := Vector2i(x, y)
			if not _dark.has(p):
				out.append(p)
	return out


func _new_fault() -> void:
	var roll := rng.randf()
	if roll < B.BLACKOUT_CHANCE_PLANT and _plant.is_empty():
		var t: float = B.BLACKOUT_TIME_PLANT * _speed
		_plant = {"left": t, "max": t, "step": 0}
		return
	var free_cells: Array = []
	for p in _lit_houses():
		if not _faults.has(p):
			free_cells.append(p)
	if free_cells.is_empty():
		return
	var kind := Kind.CABLE
	var t: float = B.BLACKOUT_TIME_CABLE
	if roll < B.BLACKOUT_CHANCE_PLANT + B.BLACKOUT_CHANCE_TRANSFORMER:
		kind = Kind.TRANSFORMER
		t = B.BLACKOUT_TIME_TRANSFORMER
	t *= _speed
	_faults[free_cells[rng.randi_range(0, free_cells.size() - 1)]] = {"kind": kind, "left": t, "max": t}


## Zona che si può toccare per una casa: tutta la cella (comoda anche col dito)
func _house_hit(p: Vector2i, pos: Vector2) -> bool:
	return _cell(p).grow(-4).has_point(pos)


func _on_press(pos: Vector2) -> void:
	# interruttori della centrale
	for i in 3:
		if _switch_rect(i).has_point(pos):
			if not _plant.is_empty():
				if i == _plant["step"]:
					_plant["step"] += 1
					if _plant["step"] >= 3:
						_plant = {}
						_fixed += 1
				else:
					_plant["step"] = 0
					_wrong = 0.4
			return
	# guasti alle case
	for p in _faults.keys():
		if _house_hit(p, pos):
			if _faults[p]["kind"] == Kind.CABLE:
				_faults.erase(p)
				_fixed += 1
			else:
				_hold_house = p
				_hold_time = 0.0
			return


func _on_drag(pos: Vector2) -> void:
	# se il dito esce dalla casa il trasformatore non si ripara
	if _faults.has(_hold_house) and not _house_hit(_hold_house, pos):
		_hold_house = Vector2i(-1, -1)


func _on_release(_pos: Vector2) -> void:
	_hold_house = Vector2i(-1, -1)


# ---------------- disegno ----------------
func _draw_game() -> void:
	var blink := int(Time.get_ticks_msec() / 150) % 2 == 0
	var plant_bad := not _plant.is_empty()
	var cable_col := (Ui.NEG_FILL if blink else CABLE_COL) if plant_bad else CABLE_COL
	# prato del quartiere
	draw_rect(_houses_region().grow(16), GRASS)
	var g := grid_layout(COLS, ROWS, _houses_region())
	var origin: Vector2 = g[0]
	var cell: float = g[1]
	var bus_x := origin.x - cell * 0.18
	var pr := _plant_rect()
	# strade sopra ogni fila di case, con il cavo principale
	for y in ROWS:
		var sy := _pole(Vector2i(0, y)).y
		draw_line(Vector2(bus_x, sy), Vector2(origin.x + cell * COLS, sy), STREET, cell * 0.16)
		draw_line(Vector2(bus_x, sy), Vector2(origin.x + cell * (COLS - 0.5), sy), cable_col, 4)
	# cavo verticale e collegamento alla centrale
	var top := _pole(Vector2i(0, 0)).y
	var bottom := _pole(Vector2i(0, ROWS - 1)).y
	draw_line(Vector2(bus_x, top), Vector2(bus_x, bottom), cable_col, 4)
	var link_y := clampf(pr.position.y + pr.size.y * 0.3, top, bottom)
	draw_line(Vector2(pr.end.x - 10, link_y), Vector2(bus_x, link_y), cable_col, 4)
	_draw_plant(blink)
	# case
	for x in COLS:
		for y in ROWS:
			_draw_house(Vector2i(x, y), blink)


func _draw_house(p: Vector2i, blink: bool) -> void:
	var r := _house_rect(p)
	var pole := _pole(p)
	var lit := not _dark.has(p)
	var f: Dictionary = _faults.get(p, {})
	# cavo che scende dal palo alla casa
	var drop_end := Vector2(pole.x, r.position.y)
	if not f.is_empty() and f["kind"] == Kind.CABLE:
		# cavo staccato: due pezzi che non si toccano, con una scintilla
		var mid := pole.lerp(drop_end, 0.5)
		draw_line(pole, mid + Vector2(-6, -4), CABLE_COL, 4)
		draw_line(drop_end, mid + Vector2(8, 6), CABLE_COL, 4)
		var spark := _tex("cavo_staccato")
		if spark != null:
			var sw := maxf(36.0, (drop_end.y - pole.y) * 0.9)
			_draw_fit(spark, Rect2(mid - Vector2(sw, sw) / 2.0, Vector2(sw, sw)).grow(4.0 if blink else 0.0))
		else:
			draw_circle(mid, 7.0, Ui.HIGHLIGHT if blink else Ui.WARN)
	else:
		draw_line(pole, drop_end, CABLE_COL, 4)
	# palo
	var pole_tex := _tex("palo")
	if pole_tex != null:
		_draw_fit(pole_tex, Rect2(pole - Vector2(14, 14), Vector2(28, 28)))
	else:
		draw_circle(pole, 5.0, CABLE_COL)
	# casa vista dall'alto: luce intorno se accesa, tetto a due falde
	var house_tex := _tex("casa_%s_%s" % [ROOF_NAMES[p.x % ROOF_NAMES.size()], "accesa" if lit else "spenta"])
	if house_tex != null:
		_draw_fit(house_tex, r.grow(r.size.x * 0.12))
	elif lit:
		draw_rect(r.grow(8), Color(Ui.HIGHLIGHT, 0.55))
	if house_tex == null:
		var roof: Color = ROOFS[p.x % ROOFS.size()]
		if not lit:
			roof = roof.lerp(Color(0.2, 0.2, 0.25), 0.75)
		draw_rect(r, roof)
		draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y / 2.0)), roof.lightened(0.15))
		draw_line(Vector2(r.position.x, r.get_center().y), Vector2(r.end.x, r.get_center().y), roof.darkened(0.3), 3)
		draw_rect(r, roof.darkened(0.35), false, 2.0)
	if f.is_empty():
		return
	# guasto: tempo che resta (anello) e cosa fare
	var c := r.get_center()
	var rad := minf(r.size.x, r.size.y) * 0.42
	var frac: float = clampf(f["left"] / f["max"], 0.0, 1.0)
	draw_circle(c, rad, Color(Ui.PANEL, 0.9))
	var ring := Ui.POS_FILL.lerp(Ui.NEG_FILL, 1.0 - frac)
	draw_arc(c, rad, -PI / 2.0, -PI / 2.0 + TAU * frac, 40, ring, 6.0)
	if f["kind"] == Kind.TRANSFORMER:
		# trasformatore bruciato: scatola scura con fumo
		var box := Rect2(c - Vector2(rad, rad) * 0.45, Vector2(rad, rad) * 0.9)
		var tr_tex := _tex("trasformatore_bruciato")
		if tr_tex != null:
			_draw_fit(tr_tex, box.grow(rad * 0.3).grow(2.0 if blink else 0.0))
		else:
			draw_rect(box, Color("#5A5F66"))
			draw_rect(box, CABLE_COL, false, 2.0)
			var smoke := 0.3 + 0.2 * float(blink)
			draw_circle(box.position + Vector2(box.size.x * 0.3, -6), rad * 0.18, Color(0.3, 0.3, 0.3, smoke))
			draw_circle(box.position + Vector2(box.size.x * 0.7, -12), rad * 0.22, Color(0.3, 0.3, 0.3, smoke))
		if p == _hold_house:
			var hf := clampf(_hold_time / B.BLACKOUT_HOLD, 0.0, 1.0)
			draw_arc(c, rad * 0.75, -PI / 2.0, -PI / 2.0 + TAU * hf, 40, Ui.PRIMARY, 8.0)
		draw_text_center(Vector2(c.x, r.end.y + 14), tr("Tieni premuto"), 16, Ui.TEXT)
	else:
		# cavo staccato: fulmine
		var s := rad * 0.5
		var pts := PackedVector2Array([c + Vector2(0.2, -1) * s, c + Vector2(-0.4, 0.1) * s, c + Vector2(0.05, 0.1) * s, c + Vector2(-0.2, 1) * s, c + Vector2(0.4, -0.15) * s, c + Vector2(-0.05, -0.15) * s])
		draw_colored_polygon(pts, Ui.WARN)
		var outline := pts.duplicate()
		outline.append(pts[0])
		draw_polyline(outline, CABLE_COL, 2.0)
		draw_text_center(Vector2(c.x, r.end.y + 14), tr("Clic"), 16, Ui.TEXT)


func _draw_plant(blink: bool) -> void:
	var pr := _plant_rect()
	var bad := not _plant.is_empty()
	# terreno della centrale
	draw_rect(pr, Color("#D9D2C3"))
	draw_rect(pr, (Ui.NEG_FILL if blink else Ui.NEG_DARK) if bad else CABLE_COL, false, 4.0 if bad else 2.0)
	# edificio con due torri di raffreddamento viste dall'alto
	var body := Rect2(pr.position + pr.size * Vector2(0.1, 0.18), pr.size * Vector2(0.8, 0.24))
	var plant_tex := _tex("centrale_guasta" if bad else "centrale")
	if plant_tex != null:
		_draw_fit(plant_tex, Rect2(pr.position + pr.size * Vector2(0.04, 0.02), pr.size * Vector2(0.92, 0.4)))
		draw_text_center(Vector2(pr.get_center().x, pr.position.y + pr.size.y * 0.44), tr("Centrale"), 20, Ui.TEXT)
	else:
		draw_rect(body, Color("#9AA5B1"))
		draw_rect(body, CABLE_COL, false, 2.0)
		var tr_rad := minf(pr.size.x * 0.14, pr.size.y * 0.07)
		for i in 2:
			var tc := Vector2(pr.position.x + pr.size.x * (0.3 + 0.4 * i), pr.position.y + pr.size.y * 0.09)
			draw_circle(tc, tr_rad, Color("#E4E7EB"))
			draw_circle(tc, tr_rad * 0.6, Color("#B5BCC4"))
			draw_arc(tc, tr_rad, 0, TAU, 32, CABLE_COL, 2.0)
		draw_text_center(body.get_center(), tr("Centrale"), 20, Ui.TEXT)
	if bad:
		# tempo che resta e cosa fare
		var frac: float = clampf(_plant["left"] / _plant["max"], 0.0, 1.0)
		var bar := Rect2(pr.position + pr.size * Vector2(0.1, 0.5), Vector2(pr.size.x * 0.8, 14))
		draw_rect(bar, Ui.INSET)
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)), Ui.POS_FILL.lerp(Ui.NEG_FILL, 1.0 - frac))
		draw_text_center(Vector2(pr.get_center().x, bar.end.y + 28), tr("Premi 1-2-3"), 20, Ui.NEG_TEXT)
	# interruttori
	for i in 3:
		var sr := _switch_rect(i)
		var col := Ui.DISABLED
		if bad:
			if i < _plant["step"]:
				col = Ui.POS_FILL
			elif i == _plant["step"]:
				col = Ui.HIGHLIGHT if blink else Ui.WARN
			else:
				col = Ui.PANEL
		if _wrong > 0.0:
			col = Ui.NEG_FILL
		var state := "spento"
		if _wrong > 0.0:
			state = "sbagliato"
		elif bad and i < _plant["step"]:
			state = "premuto"
		elif bad and i == _plant["step"]:
			state = "prossimo"
		var sw_tex := _tex("interruttore_%d_%s" % [i + 1, state])
		if sw_tex != null:
			_draw_fit(sw_tex, sr.grow(2.0 if state == "prossimo" and blink else 0.0))
			continue
		draw_rect(sr, col)
		draw_rect(sr, CABLE_COL, false, 3.0)
		draw_text_center(sr.get_center(), str(i + 1), 36, Ui.TEXT)


func _status_text() -> String:
	return tr("Riparati %d  -  Al buio %d") % [_fixed, _failed]


func _result() -> float:
	var ratio := float(_fixed) / maxf(1.0, _fixed + _failed)
	return ratio * minf(1.0, float(_fixed) / B.BLACKOUT_TARGET)


func _result_text() -> String:
	return tr("Guasti riparati: %d, case rimaste al buio: %d") % [_fixed, _failed]
