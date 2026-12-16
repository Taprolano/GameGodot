extends "res://scripts/minigames/mg_base.gd"
## Tre in fila al mercato: clicca (o trascina) una merce verso una vicina per scambiarle.
## Se si allineano 3 o più merci uguali vengono vendute e ne cadono altre (con animazione).
##  - 4 in fila: nasce una cassetta che, quando viene venduta, vende tutta la riga (o la colonna).
##  - 5 in fila: nasce un carretto; scambiato con una merce vende tutte le merci di quel tipo.
##  - Cascate: ogni nuova vendita a catena vale un moltiplicatore in più (fino a MARKET_CASCADE_MAX).
##  - Ordini dei clienti: "vendi N di X"; quando completi un ordine prendi MARKET_ORDER_BONUS punti.
## Mosse limitate (quelle che non allineano niente non contano).
## Città più grande = un tipo di merce in più e ordini più grandi.

const NAMES := ["Mele", "Pane", "Formaggio", "Pesce", "Fiori", "Verdure"]
const COLORS := [Color("#E5534B"), Color("#D9A05B"), Color("#F2D04B"), Color("#5FA8D3"), Color("#D98AD9"), Color("#7BC67E")]
const CART := 99           # tipo del carretto (non si allinea con niente)
enum Sp { NONE, ROW, COL }
const CELL_BG := Color("#F6EAD3")
const SPRITES := "res://assets/ui/minigames/market/%s.png"
const SPRITE_NAMES := ["mele", "pane", "formaggio", "pesce", "fiori", "verdure"]

var _n := 7
var _kinds := 5
var _board := {}           # Vector2i -> tipo di merce (-1 vuoto, CART carretto)
var _special := {}         # Vector2i -> Sp (cassetta che vende riga o colonna)
var _drop := {}            # Vector2i -> celle che mancano per finire di cadere (animazione)
var _sel := Vector2i(-1, -1)
var _moves := 0
var _score := 0
var _sold := 0
var _cascade := 0
var _phase := 0            # 0 fermo, 1 merci che spariscono, 2 merci che cadono
var _timer := 0.0
var _clearing := {}        # celle che stanno sparendo
var _new_specials := {}    # Vector2i -> [tipo, Sp] da mettere dopo la vendita
var _orders: Array = []    # {"kind": int, "need": int, "got": int}
var _orders_done := 0
var _end_wait := -1.0
var _level := 0.0
var _last_swap := Vector2i(-1, -1)
var _tex_cache := {}


func _setup() -> void:
	_level = city_level()
	_n = B.MARKET_SIZE
	_kinds = mini(B.MARKET_KINDS_HARD if _level >= 0.5 else B.MARKET_KINDS, NAMES.size())
	_moves = B.MARKET_MOVES
	time_limit = 90.0  # sicurezza: la partita finisce comunque
	time_left = time_limit
	_fill_board()
	for i in B.MARKET_ORDERS:
		_orders.append(_new_order())


func _fill_board() -> void:
	_board = {}
	_special = {}
	for x in _n:
		for y in _n:
			var k := rng.randi_range(0, _kinds - 1)
			# niente tris già fatti all'inizio
			while (x >= 2 and _board[Vector2i(x - 1, y)] == k and _board[Vector2i(x - 2, y)] == k) \
					or (y >= 2 and _board[Vector2i(x, y - 1)] == k and _board[Vector2i(x, y - 2)] == k):
				k = rng.randi_range(0, _kinds - 1)
			_board[Vector2i(x, y)] = k
	if not _has_moves():
		_fill_board()


func _new_order() -> Dictionary:
	var need := int(round(rng.randi_range(B.MARKET_ORDER_MIN, B.MARKET_ORDER_MAX) * lerpf(1.0, B.MARKET_ORDER_HARD_MULT, _level)))
	return {"kind": rng.randi_range(0, _kinds - 1), "need": need, "got": 0}


# ---------------- regole ----------------
## Sequenze di 3 o più uguali: [[celle], orizzontale]
func _find_runs() -> Array:
	var runs: Array = []
	for horiz in [true, false]:
		for a in _n:
			var run: Array = []
			for b in _n + 1:
				var p := Vector2i(b, a) if horiz else Vector2i(a, b)
				var k: int = _board.get(p, -1) if b < _n else -1
				if not run.is_empty() and (k < 0 or k == CART or k != _board[run[0]]):
					if run.size() >= 3:
						runs.append([run, horiz])
					run = []
				if k >= 0 and k != CART:
					run.append(p)
	return runs


func _has_moves() -> bool:
	for x in _n:
		for y in _n:
			var a := Vector2i(x, y)
			if _board[a] == CART:
				return true
			for d in [Vector2i(1, 0), Vector2i(0, 1)]:
				var b: Vector2i = a + d
				if not _board.has(b):
					continue
				_swap(a, b)
				var ok := not _find_runs().is_empty()
				_swap(a, b)
				if ok:
					return true
	return false


func _swap(a: Vector2i, b: Vector2i) -> void:
	var t: int = _board[a]
	_board[a] = _board[b]
	_board[b] = t
	var sa: int = _special.get(a, Sp.NONE)
	var sb: int = _special.get(b, Sp.NONE)
	_special.erase(a)
	_special.erase(b)
	if sb != Sp.NONE:
		_special[a] = sb
	if sa != Sp.NONE:
		_special[b] = sa


## Prepara la vendita: celle dei tris (più quelle delle cassette coinvolte) e pezzi speciali nuovi
func _start_clear(cells: Dictionary, runs: Array) -> void:
	_cascade += 1
	_new_specials = {}
	for r in runs:
		var run: Array = r[0]
		if run.size() < 4:
			continue
		var at: Vector2i = _last_swap if run.has(_last_swap) else run[1]
		if run.size() >= 5:
			_new_specials[at] = [CART, Sp.NONE]
		else:
			_new_specials[at] = [_board[at], Sp.ROW if r[1] else Sp.COL]
	# le cassette vendute vendono anche la loro riga o colonna (anche a catena)
	var queue: Array = cells.keys()
	while not queue.is_empty():
		var p: Vector2i = queue.pop_back()
		var sp: int = _special.get(p, Sp.NONE)
		if sp == Sp.NONE:
			continue
		for i in _n:
			var q := Vector2i(i, p.y) if sp == Sp.ROW else Vector2i(p.x, i)
			if not cells.has(q):
				cells[q] = true
				queue.append(q)
	for p in _new_specials:
		cells.erase(p)
	_clearing = cells
	# punti, moltiplicatore della cascata e ordini
	var mult := mini(_cascade, B.MARKET_CASCADE_MAX)
	for p in cells:
		var k: int = _board[p]
		if k < 0 or k == CART:
			continue
		_sold += 1
		_score += mult
		for o in _orders:
			if o["kind"] == k and o["got"] < o["need"]:
				o["got"] += 1
	for i in _orders.size():
		if _orders[i]["got"] >= _orders[i]["need"]:
			_score += B.MARKET_ORDER_BONUS
			_orders_done += 1
			_orders[i] = _new_order()
	_phase = 1
	_timer = 0.2


func _apply_clear() -> void:
	for p in _clearing:
		_board[p] = -1
		_special.erase(p)
	for p in _new_specials:
		_board[p] = _new_specials[p][0]
		if _new_specials[p][1] != Sp.NONE:
			_special[p] = _new_specials[p][1]
	_clearing = {}
	_new_specials = {}
	# caduta: ogni colonna si compatta verso il basso, le merci nuove arrivano dall'alto
	_drop = {}
	for x in _n:
		var write := _n - 1
		for y in range(_n - 1, -1, -1):
			var p := Vector2i(x, y)
			var v: int = _board[p]
			if v < 0:
				continue
			var dest := Vector2i(x, write)
			if dest != p:
				_board[dest] = v
				_board[p] = -1
				if _special.has(p):
					_special[dest] = _special[p]
					_special.erase(p)
				_drop[dest] = float(write - y)
			write -= 1
		var missing := write + 1
		for y in range(write, -1, -1):
			var p := Vector2i(x, y)
			_board[p] = rng.randi_range(0, _kinds - 1)
			_drop[p] = float(missing)
	_phase = 2


func _update(delta: float) -> void:
	if _end_wait >= 0.0:
		_end_wait += delta
		if _end_wait > 0.8:
			finish()
		return
	if _phase == 1:
		_timer -= delta
		if _timer <= 0.0:
			_apply_clear()
	elif _phase == 2:
		var moving := false
		for p in _drop.keys():
			_drop[p] = maxf(0.0, _drop[p] - B.MARKET_FALL_SPEED * delta)
			if _drop[p] > 0.0:
				moving = true
			else:
				_drop.erase(p)
		if not moving:
			_last_swap = Vector2i(-1, -1)
			var runs := _find_runs()
			if not runs.is_empty():
				_start_clear(_cells_of(runs), runs)
			else:
				_phase = 0
				_cascade = 0
				if _moves <= 0:
					_end_wait = 0.0
				elif not _has_moves():
					_fill_board()


func _cells_of(runs: Array) -> Dictionary:
	var cells := {}
	for r in runs:
		for p in r[0]:
			cells[p] = true
	return cells


func _try_swap(a: Vector2i, b: Vector2i) -> void:
	_sel = Vector2i(-1, -1)
	if _board[a] == CART or _board[b] == CART:
		# carretto: vende tutte le merci del tipo con cui viene scambiato
		var other: int = _board[b] if _board[a] == CART else _board[a]
		var cells := {a: true, b: true}
		if other != CART:
			for p in _board:
				if _board[p] == other:
					cells[p] = true
		_moves -= 1
		_cascade = 0
		_start_clear(cells, [])
		return
	_swap(a, b)
	var runs := _find_runs()
	if runs.is_empty():
		_swap(a, b)   # nessun tris: si torna indietro, la mossa non conta
		return
	_moves -= 1
	_cascade = 0
	_last_swap = b
	_start_clear(_cells_of(runs), runs)


func _cell_at(pos: Vector2) -> Vector2i:
	var g := _grid()
	var p: Vector2 = (pos - g[0]) / g[1]
	var c := Vector2i(floori(p.x), floori(p.y))
	return c if _board.has(c) else Vector2i(-1, -1)


func _on_press(pos: Vector2) -> void:
	if _phase != 0 or _end_wait >= 0.0:
		return
	var c := _cell_at(pos)
	if c == Vector2i(-1, -1):
		return
	if _sel != Vector2i(-1, -1) and absi(c.x - _sel.x) + absi(c.y - _sel.y) == 1:
		_try_swap(_sel, c)
	else:
		_sel = c


func _on_drag(pos: Vector2) -> void:
	# trascinare una merce su quella vicina la scambia (comodo col dito)
	if _phase != 0 or _end_wait >= 0.0 or _sel == Vector2i(-1, -1):
		return
	var c := _cell_at(pos)
	if c != Vector2i(-1, -1) and absi(c.x - _sel.x) + absi(c.y - _sel.y) == 1:
		_try_swap(_sel, c)


# ---------------- disegno ----------------
## Sprite renderizzato dai modellini 3D (null se manca: si usa il disegno semplice)
func _tex(name: String) -> Texture2D:
	if not _tex_cache.has(name):
		var path := SPRITES % name
		_tex_cache[name] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _tex_cache[name]


func _grid() -> Array:
	return grid_layout(_n, _n, area.grow_individual(0, 0, -380, 0))


func _draw_game() -> void:
	var g := _grid()
	var origin: Vector2 = g[0]
	var cell: float = g[1]
	var board_rect := Rect2(origin, Vector2(_n, _n) * cell)
	draw_rect(board_rect.grow(8), Ui.PANEL_BORDER)
	var cell_tex := _tex("cella")
	for p in _board:
		var cr := Rect2(origin + Vector2(p) * cell, Vector2(cell, cell)).grow(-2)
		if cell_tex:
			draw_texture_rect(cell_tex, cr, false)
		else:
			draw_rect(cr, CELL_BG)
	for p in _board:
		var k: int = _board[p]
		if k < 0:
			continue
		var r := Rect2(origin + Vector2(p) * cell, Vector2(cell, cell))
		r.position.y -= _drop.get(p, 0.0) * cell
		if r.end.y < board_rect.position.y:
			continue
		_draw_good(r, k, _special.get(p, Sp.NONE))
		if _clearing.has(p):
			draw_circle(r.get_center(), cell * 0.42, Color(1, 1, 1, 0.7))
		if p == _sel:
			draw_rect(r.grow(-2), Ui.PRIMARY, false, 4.0)
	# copre le merci che stanno ancora cadendo sopra la griglia
	draw_rect(Rect2(board_rect.position.x - 8, area.position.y - 200, board_rect.size.x + 16, board_rect.position.y - 8 - area.position.y + 200), BG_COLOR)
	if _cascade > 1:
		draw_text_center(Vector2(board_rect.get_center().x, board_rect.position.y - 22), tr("Cascata x%d") % mini(_cascade, B.MARKET_CASCADE_MAX), 28, Ui.POS_TEXT)
	_draw_orders(Rect2(Vector2(area.end.x - 340, area.position.y + 20), Vector2(340, 300)))


func _draw_good(r: Rect2, k: int, sp: int) -> void:
	var c := r.get_center()
	var rad := r.size.x * 0.36
	var t := _tex("carretto" if k == CART else SPRITE_NAMES[k])
	if t:
		draw_texture_rect(t, r.grow(-r.size.x * 0.08), false)
		if sp == Sp.ROW or sp == Sp.COL:
			var ov := _tex("speciale_riga" if sp == Sp.ROW else "speciale_colonna")
			if ov:
				draw_texture_rect(ov, r, false)
				return
		else:
			return
	if k == CART:
		# carretto con le ruote, con tutti i colori sopra
		var body := Rect2(c - Vector2(rad, rad * 0.4), Vector2(rad * 2.0, rad * 0.9))
		draw_rect(body, Color("#A86B3C"))
		draw_rect(body, Ui.TEXT, false, 2.0)
		for i in COLORS.size():
			draw_circle(body.position + Vector2(rad * 0.3 + i * rad * 0.28, -4), rad * 0.18, COLORS[i])
		draw_circle(Vector2(body.position.x + rad * 0.5, body.end.y), rad * 0.22, Ui.TEXT)
		draw_circle(Vector2(body.end.x - rad * 0.5, body.end.y), rad * 0.22, Ui.TEXT)
		return
	draw_circle(c, rad, COLORS[k])
	draw_arc(c, rad, 0, TAU, 32, Ui.TEXT, 2.0)
	draw_text_center(c, tr(NAMES[k]).substr(0, 1), int(r.size.x * 0.36), Ui.TEXT)
	if sp == Sp.ROW:
		draw_line(c + Vector2(-rad - 6, -rad * 0.55), c + Vector2(rad + 6, -rad * 0.55), Ui.WHITE, 4.0)
		draw_line(c + Vector2(-rad - 6, rad * 0.55), c + Vector2(rad + 6, rad * 0.55), Ui.WHITE, 4.0)
	elif sp == Sp.COL:
		draw_line(c + Vector2(-rad * 0.55, -rad - 6), c + Vector2(-rad * 0.55, rad + 6), Ui.WHITE, 4.0)
		draw_line(c + Vector2(rad * 0.55, -rad - 6), c + Vector2(rad * 0.55, rad + 6), Ui.WHITE, 4.0)
	if sp != Sp.NONE:
		draw_arc(c, rad + 3, 0, TAU, 32, Ui.HIGHLIGHT, 3.0)


func _draw_orders(box: Rect2) -> void:
	draw_rect(box, Ui.PANEL)
	draw_rect(box, Ui.PANEL_BORDER, false, 2.0)
	draw_text_center(Vector2(box.get_center().x, box.position.y + 30), tr("Ordini dei clienti"), 24)
	for i in _orders.size():
		var o: Dictionary = _orders[i]
		var y := box.position.y + 90 + i * 90
		var k: int = o["kind"]
		var icon := _tex(SPRITE_NAMES[k] + "_icona")
		if icon:
			draw_texture_rect(icon, Rect2(Vector2(box.position.x + 20, y - 24), Vector2(48, 48)), false)
		else:
			draw_circle(Vector2(box.position.x + 44, y), 24, COLORS[k])
			draw_text_center(Vector2(box.position.x + 44, y), tr(NAMES[k]).substr(0, 1), 20)
		var font := get_theme_default_font()
		draw_string(font, Vector2(box.position.x + 84, y - 4), tr("%s: vendine %d") % [tr(NAMES[k]), o["need"]], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Ui.TEXT)
		var bar := Rect2(Vector2(box.position.x + 84, y + 8), Vector2(box.size.x - 110, 14))
		draw_rect(bar, Ui.INSET)
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(float(o["got"]) / o["need"], 0.0, 1.0), bar.size.y)), Ui.POS_FILL)
		draw_string(font, Vector2(bar.end.x - 50, bar.end.y + 22), "%d/%d" % [o["got"], o["need"]], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Ui.TEXT)


func _status_text() -> String:
	return tr("Mosse %d  -  Punti %d") % [_moves, _score]


func _result() -> float:
	return float(_score) / B.MARKET_TARGET


func _result_text() -> String:
	return tr("Merci vendute: %d, ordini completati: %d") % [_sold, _orders_done]
