extends "res://scripts/minigames/mg_base.gd"
## Traffico: 4 incroci disposti a quadrato, ognuno col suo semaforo.
##  - Clic su un incrocio: cambia il suo semaforo (verde alle auto orizzontali o a quelle verticali).
##  - Ogni auto ha una freccia che dice dove svolta al prossimo incrocio (dritto, destra, sinistra).
##  - L'ambulanza non deve fermarsi: ogni volta che resta ferma si perdono punti.
##  - Due auto che arrivano da direzioni diverse nello stesso incrocio si scontrano e lo bloccano
##    finché non si clicca il carro attrezzi.
##  - Se una coda arriva al bordo dello schermo si perde 1 vita su TRAFFIC_LIVES (e quella coda se ne va).
##  - Verso la fine c'è l'ora di punta: le auto arrivano più spesso.
## Si guida a destra. Città più grande = auto più frequenti.

const CAR := Vector2(46, 26)        # lunghezza e larghezza di un'auto
const HALF_ROAD := 40.0             # metà larghezza della strada
const LANE := HALF_ROAD / 2.0       # distanza della corsia dal centro strada
const GAP := 62.0                   # distanza minima tra due auto in coda
const CAR_COLORS := [Color("#E8735A"), Color("#5FA8D3"), Color("#F2B233"), Color("#7BC67E"), Color("#B48AD9")]
const ROAD := Color("#59626B")
const GRASS := Color("#BFE3C0")
const DIRS := [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]
## Sprite dai modellini 3D (tools/models3d/blocks/sprite_minigiochi.py), visti dall'alto con il
## muso verso +X. Se un file manca si disegna come prima con le forme semplici.
const SPRITES := "res://assets/ui/minigames/traffic/%s.png"
const CAR_SPRITES := ["auto_rossa", "auto_blu", "auto_gialla", "auto_verde", "auto_viola"]
const TURN_SPRITES := {-1: "freccia_sinistra", 0: "freccia_dritto", 1: "freccia_destra"}
var _tex_cache := {}


func _tex(name: String) -> Texture2D:
	if not _tex_cache.has(name):
		var path := SPRITES % name
		_tex_cache[name] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _tex_cache[name]

## Incroci: centro, semaforo (true = verde alle orizzontali), scontro in corso
var _cross: Array = []      # {"c": Vector2, "h_green": bool, "wreck": Array}
var _cars: Array = []       # {"pos", "dir", "turn" (-1 sinistra, 0 dritto, 1 destra), "at", "entry", "amb", "col", "still", "fined"}
var _spawn := 0.3
var _passed := 0
var _amb_passed := 0
var _crashes := 0
var _amb_stops := 0
var _lives := 0
var _speed_mult := 1.0
var _pops: Array = []       # {"pos", "text", "color", "life"}


func _setup() -> void:
	time_limit = B.TRAFFIC_DURATION
	time_left = time_limit
	_lives = B.TRAFFIC_LIVES
	_speed_mult = lerpf(1.0, B.TRAFFIC_HARD_MULT, city_level())
	for y in 2:
		for x in 2:
			_cross.append({"c": Vector2.ZERO, "h_green": (x + y) % 2 == 0, "wreck": []})
	_place_crossings()
	resized.connect(_place_crossings)


func _place_crossings() -> void:
	for i in _cross.size():
		var x := i % 2
		var y := i / 2
		_cross[i]["c"] = area.position + area.size * Vector2(0.34 + 0.32 * x, 0.3 + 0.4 * y)


static func _right(d: Vector2) -> Vector2:
	return Vector2(-d.y, d.x)


func _roll_turn() -> int:
	var r := rng.randf()
	if r < B.TRAFFIC_STRAIGHT_CHANCE:
		return 0
	return -1 if r < B.TRAFFIC_STRAIGHT_CHANCE + (1.0 - B.TRAFFIC_STRAIGHT_CHANCE) / 2.0 else 1


func _progress() -> float:
	return 1.0 - time_left / time_limit


func _rush() -> bool:
	return _progress() >= B.TRAFFIC_RUSH_START


# ---------------- strade e corsie ----------------
## Punti di ingresso: [posizione, direzione] per ognuna delle 8 corsie che entrano
func _entries() -> Array:
	var out: Array = []
	for i in 2:
		var cx: float = _cross[i]["c"].x
		var cy: float = _cross[i * 2]["c"].y
		# strada verticale x = cx: dall'alto si va giù (corsia a sinistra dello schermo), dal basso su
		out.append([Vector2(cx - LANE, area.position.y - CAR.x / 2.0), Vector2.DOWN])
		out.append([Vector2(cx + LANE, area.end.y + CAR.x / 2.0), Vector2.UP])
		# strada orizzontale y = cy
		out.append([Vector2(area.position.x - CAR.x / 2.0, cy + LANE), Vector2.RIGHT])
		out.append([Vector2(area.end.x + CAR.x / 2.0, cy - LANE), Vector2.LEFT])
	return out


## Prossimo incrocio sulla strada dell'auto: [indice, distanza dal centro lungo la marcia] o [-1, 0]
func _next_cross(car: Dictionary) -> Array:
	var best := -1
	var best_a := INF
	var d: Vector2 = car["dir"]
	for i in _cross.size():
		var rel: Vector2 = _cross[i]["c"] - car["pos"]
		if absf(rel.dot(_right(d))) > HALF_ROAD:
			continue
		var a := rel.dot(d)
		if a > -HALF_ROAD - CAR.x / 2.0 and a < best_a:
			best = i
			best_a = a
	return [best, best_a]


func _in_box(i: int, p: Vector2) -> bool:
	var rel: Vector2 = (p - _cross[i]["c"]).abs()
	return rel.x < HALF_ROAD + 2.0 and rel.y < HALF_ROAD + 2.0


# ---------------- logica ----------------
func _update(delta: float) -> void:
	# nuove auto
	_spawn -= delta
	if _spawn <= 0.0:
		_spawn = B.TRAFFIC_SPAWN_EVERY * _speed_mult * (B.TRAFFIC_RUSH_MULT if _rush() else 1.0) * rng.randf_range(0.7, 1.3)
		var e: Array = _entries()[rng.randi_range(0, 7)]
		var free := true
		for car in _cars:
			if car["pos"].distance_to(e[0]) < GAP:
				free = false
		if free:
			_cars.append({"pos": e[0], "dir": e[1], "turn": _roll_turn(), "at": -1, "entry": {},
				"amb": rng.randf() < B.TRAFFIC_AMBULANCE_CHANCE, "col": CAR_COLORS[rng.randi_range(0, CAR_COLORS.size() - 1)],
				"still": 0.0, "fined": false})
	_move_cars(delta)
	_check_crashes()
	_check_queues()
	# auto uscite
	var out_rect := area.grow(CAR.x)
	for car in _cars.duplicate():
		if not out_rect.has_point(car["pos"]):
			_cars.erase(car)
			if car["amb"]:
				_amb_passed += 1
			else:
				_passed += 1
	for pop in _pops.duplicate():
		pop["life"] -= delta
		pop["pos"] += Vector2(0, -50 * delta)
		if pop["life"] <= 0.0:
			_pops.erase(pop)


func _move_cars(delta: float) -> void:
	var step_max: float = B.TRAFFIC_SPEED * delta
	for car in _cars:
		var d: Vector2 = car["dir"]
		var p: Vector2 = car["pos"]
		var step := step_max
		# coda: non avvicinarsi all'auto davanti nella stessa corsia
		for other in _cars:
			if other == car or other["dir"] != d:
				continue
			var rel: Vector2 = other["pos"] - p
			if absf(rel.dot(_right(d))) < LANE * 0.8:
				var a := rel.dot(d)
				if a > 0.0:
					step = minf(step, maxf(0.0, a - GAP))
		# semaforo rosso o incrocio bloccato: fermarsi alla linea
		var nc := _next_cross(car)
		var idx: int = nc[0]
		if idx >= 0 and idx != car["at"]:
			var cr: Dictionary = _cross[idx]
			var green: bool = cr["h_green"] == (d.y == 0.0)
			if not green or not cr["wreck"].is_empty():
				var stop: float = nc[1] - (HALF_ROAD + CAR.x / 2.0 + 4.0)
				if stop >= -1.0:
					step = minf(step, maxf(0.0, stop))
		# avanzare, svoltando quando si arriva sulla corsia di uscita
		if idx >= 0 and idx != car["at"]:
			var c: Vector2 = _cross[idx]["c"]
			var turn: int = car["turn"]
			if turn == 0:
				if (c - p).dot(d) - step < 0.0:
					car["at"] = idx
					car["turn"] = _roll_turn()
			else:
				var nd: Vector2 = _right(d) if turn == 1 else -_right(d)
				var tp: Vector2 = c + _right(d) * LANE + _right(nd) * LANE
				var t := (tp - p).dot(d)
				if t <= step:
					p = tp + nd * maxf(0.0, step - maxf(t, 0.0))
					car["dir"] = nd
					car["at"] = idx
					car["turn"] = _roll_turn()
					step = -1.0
		if step >= 0.0:
			p += d * step
		car["still"] = car["still"] + delta if step == 0.0 else 0.0
		if step != 0.0:
			car["fined"] = false
		car["pos"] = p
		# ambulanza ferma: punti persi una volta per ogni fermata
		if car["amb"] and car["still"] >= 0.3 and not car["fined"]:
			car["fined"] = true
			_amb_stops += 1
			_pops.append({"pos": p, "text": "-%d" % B.TRAFFIC_AMBULANCE_PENALTY, "color": Ui.NEG_TEXT, "life": 1.0})


func _check_crashes() -> void:
	for i in _cross.size():
		var inside: Array = []
		for car in _cars:
			if _in_box(i, car["pos"]):
				if not car["entry"].has(i):
					car["entry"][i] = car["dir"].y == 0.0
				inside.append(car)
		for a in inside.size():
			for b in range(a + 1, inside.size()):
				var ca: Dictionary = inside[a]
				var cb: Dictionary = inside[b]
				if ca["entry"][i] != cb["entry"][i] and ca["pos"].distance_to(cb["pos"]) < CAR.x * 0.75 \
						and _cars.has(ca) and _cars.has(cb):
					_crashes += 1
					_cars.erase(ca)
					_cars.erase(cb)
					_cross[i]["wreck"].append(ca)
					_cross[i]["wreck"].append(cb)
					_pops.append({"pos": _cross[i]["c"], "text": "-%d" % B.TRAFFIC_CRASH_PENALTY, "color": Ui.NEG_TEXT, "life": 1.0})


func _check_queues() -> void:
	for e in _entries():
		var ep: Vector2 = e[0]
		var d: Vector2 = e[1]
		var jam := false
		for car in _cars:
			if car["dir"] == d and car["still"] > 0.2 and car["pos"].distance_to(ep) < CAR.x * 0.6:
				jam = true
		if not jam:
			continue
		_lives -= 1
		_pops.append({"pos": ep - d * -80.0, "text": tr("-1 vita"), "color": Ui.NEG_TEXT, "life": 1.2})
		# la coda se ne va: tutte le auto di quella corsia che non hanno ancora passato un incrocio
		for car in _cars.duplicate():
			if car["dir"] == d and car["at"] == -1 and absf((car["pos"] - ep).dot(_right(d))) < LANE * 0.8:
				_cars.erase(car)
		if _lives <= 0:
			finish()
			return


func _on_press(pos: Vector2) -> void:
	for cr in _cross:
		var c: Vector2 = cr["c"]
		if Rect2(c - Vector2.ONE * (HALF_ROAD + 40.0), Vector2.ONE * (HALF_ROAD + 40.0) * 2.0).has_point(pos):
			if not cr["wreck"].is_empty():
				cr["wreck"] = []    # arriva il carro attrezzi
			else:
				cr["h_green"] = not cr["h_green"]
			return


# ---------------- disegno ----------------
func _draw_game() -> void:
	draw_rect(area, GRASS)
	var blink := int(Time.get_ticks_msec() / 200) % 2 == 0
	# strade
	for i in 2:
		var cx: float = _cross[i]["c"].x
		var cy: float = _cross[i * 2]["c"].y
		draw_rect(Rect2(cx - HALF_ROAD, area.position.y, HALF_ROAD * 2.0, area.size.y), ROAD)
		draw_rect(Rect2(area.position.x, cy - HALF_ROAD, area.size.x, HALF_ROAD * 2.0), ROAD)
	# linee di mezzeria tratteggiate
	for i in 2:
		var cx: float = _cross[i]["c"].x
		var cy: float = _cross[i * 2]["c"].y
		var y := area.position.y
		while y < area.end.y:
			draw_rect(Rect2(cx - 2, y, 4, 18), Color(1, 1, 1, 0.6))
			y += 36.0
		var x := area.position.x
		while x < area.end.x:
			draw_rect(Rect2(x, cy - 2, 18, 4), Color(1, 1, 1, 0.6))
			x += 36.0
	# incroci: fondo, linee di stop colorate col semaforo
	for cr in _cross:
		var c: Vector2 = cr["c"]
		draw_rect(Rect2(c - Vector2.ONE * HALF_ROAD, Vector2.ONE * HALF_ROAD * 2.0), ROAD.lightened(0.08))
		var hg: bool = cr["h_green"]
		var hc := Ui.POS_FILL if hg else Ui.NEG_FILL
		var vc := Ui.NEG_FILL if hg else Ui.POS_FILL
		var o := HALF_ROAD + 4.0
		draw_rect(Rect2(c + Vector2(-o - 6, 0), Vector2(6, HALF_ROAD)), hc)        # da sinistra
		draw_rect(Rect2(c + Vector2(o, -HALF_ROAD), Vector2(6, HALF_ROAD)), hc)   # da destra
		draw_rect(Rect2(c + Vector2(-HALF_ROAD, -o - 6), Vector2(HALF_ROAD, 6)), vc)  # dall'alto
		draw_rect(Rect2(c + Vector2(0, o), Vector2(HALF_ROAD, 6)), vc)           # dal basso
		_draw_light(c + Vector2(HALF_ROAD + 26, -HALF_ROAD - 26), hg)
	for car in _cars:
		_draw_car(car, blink)
	# scontri e carro attrezzi
	for cr in _cross:
		if cr["wreck"].is_empty():
			continue
		for car in cr["wreck"]:
			_draw_car(car, false, true)
		var c: Vector2 = cr["c"]
		_draw_tow(c + Vector2(0, -HALF_ROAD - 46), blink)
		draw_text_center(c + Vector2(0, HALF_ROAD + 26), tr("Clic: carro attrezzi"), 18, Ui.NEG_TEXT)
	if _rush() and blink:
		draw_text_center(Vector2(area.get_center().x, area.position.y + 24), tr("Ora di punta!"), 30, Ui.NEG_TEXT)
	for pop in _pops:
		var a: float = clampf(pop["life"], 0.0, 1.0)
		draw_text_center(pop["pos"], pop["text"], 26, Color(pop["color"], a))


## Semaforo all'angolo: luce in alto per le verticali, in basso per le orizzontali
func _draw_light(p: Vector2, h_green: bool) -> void:
	var box := Rect2(p - Vector2(15, 28), Vector2(30, 56))
	var tex := _tex("semaforo_orizzontale_verde" if h_green else "semaforo_verticale_verde")
	if tex != null:
		draw_texture_rect(tex, box, false)
		return
	draw_rect(box, Ui.TEXT)
	draw_circle(p + Vector2(0, -13), 10.0, Ui.NEG_FILL if h_green else Ui.POS_FILL)
	draw_circle(p + Vector2(0, 13), 10.0, Ui.POS_FILL if h_green else Ui.NEG_FILL)
	# simboli: freccia verticale sopra, orizzontale sotto
	draw_line(p + Vector2(0, -19), p + Vector2(0, -7), Ui.TEXT, 2.0)
	draw_line(p + Vector2(-6, 13), p + Vector2(6, 13), Ui.TEXT, 2.0)


func _draw_car(car: Dictionary, blink: bool, wrecked := false) -> void:
	var d: Vector2 = car["dir"]
	draw_set_transform(car["pos"], d.angle(), Vector2.ONE)
	var body := Rect2(-CAR / 2.0, CAR)
	var sprite: String = "auto_incidentata" if wrecked else ("ambulanza" if car["amb"] else CAR_SPRITES[maxi(0, CAR_COLORS.find(car["col"])) % CAR_SPRITES.size()])
	var tex := _tex(sprite)
	if tex != null:
		draw_texture_rect(tex, body, false)
		if car["amb"] and not wrecked and blink:
			draw_circle(Vector2(CAR.x * 0.08, 0), 7.0, Color(Ui.PRIMARY, 0.6))   # lampeggiante acceso
		var arrow_tex := _tex(TURN_SPRITES.get(car["turn"], "freccia_dritto"))
		if not car["amb"] and not wrecked and arrow_tex != null:
			draw_texture_rect(arrow_tex, Rect2(Vector2(-CAR.x * 0.3, -CAR.y * 0.42), Vector2(CAR.y, CAR.y) * 0.84), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	var col: Color = Ui.WHITE if car["amb"] else car["col"]
	if wrecked:
		col = col.darkened(0.45)
	draw_rect(body, col)
	draw_rect(body, Ui.TEXT, false, 2.0)
	# parabrezza verso il davanti
	draw_rect(Rect2(Vector2(CAR.x * 0.12, -CAR.y * 0.38), Vector2(CAR.x * 0.16, CAR.y * 0.76)), Color("#BFE3F5"))
	if car["amb"]:
		draw_rect(Rect2(Vector2(-CAR.x * 0.3, -3), Vector2(CAR.x * 0.3, 6)), Ui.NEG_FILL)
		draw_rect(Rect2(Vector2(-CAR.x * 0.18, -CAR.y * 0.32), Vector2(6, CAR.y * 0.64)), Ui.NEG_FILL)
		draw_circle(Vector2(CAR.x * 0.02, 0), 5.0, Ui.PRIMARY if blink else Ui.NEG_FILL)
	elif not wrecked:
		# freccia di svolta sul tetto
		var t: int = car["turn"]
		var tip := Vector2(-CAR.x * 0.12, 0)
		if t == 0:
			_arrow(Vector2(-CAR.x * 0.38, 0), tip + Vector2(6, 0))
		else:
			var side := Vector2(0, CAR.y * 0.42 * t)
			draw_line(Vector2(-CAR.x * 0.38, 0), tip, Ui.TEXT, 3.0)
			_arrow(tip, tip + side)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _arrow(a: Vector2, b: Vector2) -> void:
	draw_line(a, b, Ui.TEXT, 3.0)
	var dir := (b - a).normalized()
	var n := Vector2(-dir.y, dir.x)
	draw_colored_polygon(PackedVector2Array([b + dir * 5.0, b - dir * 3.0 + n * 5.0, b - dir * 3.0 - n * 5.0]), Ui.TEXT)


func _draw_tow(p: Vector2, blink: bool) -> void:
	var body := Rect2(p - Vector2(34, 14), Vector2(48, 28))
	var tex := _tex("carro_attrezzi")
	if tex != null:
		draw_texture_rect(tex, Rect2(p - Vector2(41, 18), Vector2(82, 36)), false)
		draw_circle(p + Vector2(0, -2), 6.0, Color(Ui.WARN if blink else Ui.HIGHLIGHT, 0.7))
		return
	draw_rect(body, Ui.WARN)
	draw_rect(body, Ui.TEXT, false, 2.0)
	draw_rect(Rect2(p + Vector2(14, -8), Vector2(20, 22)), Ui.WARN.darkened(0.15))
	draw_rect(Rect2(p + Vector2(14, -8), Vector2(20, 22)), Ui.TEXT, false, 2.0)
	draw_line(p + Vector2(-34, -6), p + Vector2(-48, 6), Ui.TEXT, 3.0)
	draw_arc(p + Vector2(-48, 11), 5.0, -PI / 2.0, PI, 12, Ui.TEXT, 3.0)
	draw_circle(p + Vector2(-10, -18), 5.0, Ui.WARN if blink else Ui.HIGHLIGHT)


func _score() -> int:
	return _passed + _amb_passed * B.TRAFFIC_AMBULANCE_BONUS - _crashes * B.TRAFFIC_CRASH_PENALTY \
			- _amb_stops * B.TRAFFIC_AMBULANCE_PENALTY


func _status_text() -> String:
	return tr("Punti %d  -  Vite %d") % [_score(), _lives]


func _result() -> float:
	return float(_score()) / B.TRAFFIC_TARGET


func _result_text() -> String:
	return tr("Auto passate: %d, ambulanze: %d, scontri: %d") % [_passed, _amb_passed, _crashes]
