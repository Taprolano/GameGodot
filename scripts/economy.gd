extends RefCounted
## Le regole dell'economia, senza grafica.
## La usano sia il gioco (game.gd) sia il simulatore (tools/simulate.gd).

const B = preload("res://scripts/balance.gd")

# --- Stato salvato ---
var coins := 0.0
var materials := 0.0
var coins_total := 0.0      # monete guadagnate in questa partita (serve per gli sblocchi)
var play_time := 0.0        # secondi di gioco
var buildings := {}         # Vector2i -> {"type": String, "level": int}
var districts := {}         # Vector2i -> true (quartieri comprati)

# --- Valori calcolati (non salvati) ---
var citizens := 0.0
var workers_needed := 0.0
var energy_prod := 0.0
var energy_use := 0.0
var happiness := 50.0
var coins_rate := 0.0       # monete al secondo
var materials_rate := 0.0   # materiali al secondo
var house_happiness := {}   # Vector2i -> felicità di quella casa
var building_output := {}   # Vector2i -> testo con cosa produce quell'edificio


func _init() -> void:
	reset()


func reset() -> void:
	coins = B.START_COINS
	materials = 0.0
	coins_total = 0.0
	play_time = 0.0
	buildings = {}
	districts = {Vector2i(0, 0): true}
	recompute()


# ---------------------------------------------------------------- tempo
func tick(dt: float) -> void:
	coins += coins_rate * dt
	coins_total += coins_rate * dt
	materials += materials_rate * dt
	play_time += dt


func add_coins(amount: float) -> void:
	coins += amount
	coins_total += amount


# ---------------------------------------------------------------- mappa
func in_grid(pos: Vector2i) -> bool:
	return pos.x >= 0 and pos.y >= 0 and pos.x < B.GRID_SIZE and pos.y < B.GRID_SIZE


func district_of(pos: Vector2i) -> Vector2i:
	return pos / B.DISTRICT_SIZE


func cell_unlocked(pos: Vector2i) -> bool:
	return in_grid(pos) and districts.has(district_of(pos))


func district_cost(d: Vector2i) -> float:
	return B.DISTRICT_COSTS.get(d, 0.0)


func buy_district(d: Vector2i) -> String:
	if districts.has(d):
		return "Quartiere già tuo"
	var c := district_cost(d)
	if materials < c:
		return "Servono %d materiali" % ceili(c)
	materials -= c
	districts[d] = true
	recompute()
	return ""


# ---------------------------------------------------------------- edifici
func count_of(type: String) -> int:
	var n := 0
	for pos in buildings:
		if buildings[pos]["type"] == type:
			n += 1
	return n


func is_unlocked(type: String) -> bool:
	return coins_total >= B.BUILDINGS[type]["unlock_total"]


func next_build_cost(type: String) -> Vector2:
	return B.build_cost(type, count_of(type))


func can_afford(cost: Vector2) -> bool:
	return coins >= cost.x and materials >= cost.y


func can_build(type: String, pos: Vector2i) -> String:
	if not is_unlocked(type):
		return "Non ancora sbloccato"
	if not cell_unlocked(pos):
		return "Quartiere non comprato"
	if buildings.has(pos):
		return "Lotto occupato"
	if not can_afford(next_build_cost(type)):
		return "Risorse insufficienti"
	return ""


func build(type: String, pos: Vector2i) -> String:
	var err := can_build(type, pos)
	if err != "":
		return err
	var c := next_build_cost(type)
	coins -= c.x
	materials -= c.y
	buildings[pos] = {"type": type, "level": 1}
	recompute()
	return ""


func upgrade(pos: Vector2i) -> String:
	if not buildings.has(pos):
		return "Nessun edificio"
	var b: Dictionary = buildings[pos]
	var c := B.upgrade_cost(b["type"], b["level"])
	if not can_afford(c):
		return "Risorse insufficienti"
	coins -= c.x
	materials -= c.y
	b["level"] += 1
	recompute()
	return ""


func move(from: Vector2i, to: Vector2i) -> String:
	# spostare è gratis: sbagliare la disposizione non punisce
	if not buildings.has(from):
		return "Nessun edificio"
	if not cell_unlocked(to):
		return "Quartiere non comprato"
	if buildings.has(to):
		return "Lotto occupato"
	buildings[to] = buildings[from]
	buildings.erase(from)
	recompute()
	return ""


# ---------------------------------------------------------------- calcolo produzione
static func _dist(a: Vector2i, b: Vector2i) -> int:
	# distanza "a quadrati": i lotti in diagonale contano come vicini
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


func recompute() -> void:
	citizens = 0.0
	workers_needed = 0.0
	energy_prod = B.BASE_ENERGY
	energy_use = 0.0
	house_happiness = {}
	building_output = {}

	# 1) abitanti, lavoratori, energia
	for pos in buildings:
		var b: Dictionary = buildings[pos]
		var d: Dictionary = B.BUILDINGS[b["type"]]
		var lm := B.level_mult(b["level"])
		citizens += d.get("citizens", 0.0) * lm
		workers_needed += d.get("workers", 0.0) * b["level"]
		energy_use += d.get("energy_use", 0.0) * b["level"]
		energy_prod += d.get("energy", 0.0) * lm

	# 2) felicità di ogni casa
	var total_h := 0.0
	for pos in buildings:
		if buildings[pos]["type"] != "casa":
			continue
		var h := B.BASE_HAPPINESS
		for other in buildings:
			var ob: Dictionary = buildings[other]
			var od: Dictionary = B.BUILDINGS[ob["type"]]
			var dist := _dist(pos, other)
			if od.has("happiness") and dist <= od["happiness_radius"]:
				h += od["happiness"] * (1.0 + 0.1 * (ob["level"] - 1))
			if od.has("unhappiness") and dist <= od["unhappiness_radius"]:
				h -= od["unhappiness"]
		h = clampf(h, 0.0, 100.0)
		house_happiness[pos] = h
		total_h += h
	happiness = total_h / house_happiness.size() if house_happiness.size() > 0 else B.BASE_HAPPINESS

	# 3) moltiplicatori globali
	var hm := B.happiness_mult(happiness)
	var em := B.energy_mult(energy_prod, energy_use)
	var wm := B.workers_mult(citizens, workers_needed)

	# 4) produzione
	coins_rate = citizens * B.TAX_PER_CITIZEN * hm
	materials_rate = 0.0
	for pos in buildings:
		var b: Dictionary = buildings[pos]
		var d: Dictionary = B.BUILDINGS[b["type"]]
		var lm := B.level_mult(b["level"])
		if d.has("coins"):
			var houses := 0
			for other in buildings:
				if other != pos and buildings[other]["type"] == "casa" and _dist(pos, other) <= d["house_bonus_radius"]:
					houses += 1
			var r: float = d["coins"] * lm * (1.0 + d["house_bonus"] * houses) * wm * em * hm
			coins_rate += r
			building_output[pos] = "%.2f monete/s (%d case vicine)" % [r, houses]
		if d.has("materials"):
			var r: float = d["materials"] * lm * wm * em * hm
			materials_rate += r
			building_output[pos] = "%.2f materiali/s" % r
		if d.has("citizens"):
			building_output[pos] = "%d abitanti, felicità %d" % [roundi(d["citizens"] * lm), roundi(house_happiness[pos])]
		if d.has("energy"):
			building_output[pos] = "+%d energia" % roundi(d["energy"] * lm)
		if d.has("happiness"):
			building_output[pos] = "+%.1f felicità alle case entro %d lotti" % [d["happiness"] * (1.0 + 0.1 * (b["level"] - 1)), d["happiness_radius"]]


func multipliers() -> Dictionary:
	return {
		"felicità": B.happiness_mult(happiness),
		"energia": B.energy_mult(energy_prod, energy_use),
		"lavoratori": B.workers_mult(citizens, workers_needed),
	}


# ---------------------------------------------------------------- salvataggio
static func _key(p: Vector2i) -> String:
	return "%d,%d" % [p.x, p.y]


static func _pos(k: String) -> Vector2i:
	var parts := k.split(",")
	return Vector2i(int(parts[0]), int(parts[1]))


func to_dict() -> Dictionary:
	var bl := {}
	for pos in buildings:
		bl[_key(pos)] = buildings[pos].duplicate()
	var dl := []
	for d in districts:
		dl.append(_key(d))
	return {
		"coins": coins, "materials": materials, "coins_total": coins_total,
		"play_time": play_time, "buildings": bl, "districts": dl,
	}


func from_dict(data: Dictionary) -> void:
	reset()
	coins = data.get("coins", coins)
	materials = data.get("materials", 0.0)
	coins_total = data.get("coins_total", 0.0)
	play_time = data.get("play_time", 0.0)
	buildings = {}
	var bl: Dictionary = data.get("buildings", {})
	for k in bl:
		var b: Dictionary = bl[k]
		if B.BUILDINGS.has(b.get("type", "")):
			buildings[_pos(k)] = {"type": b["type"], "level": int(b.get("level", 1))}
	districts = {}
	for k in data.get("districts", ["0,0"]):
		districts[_pos(k)] = true
	districts[Vector2i(0, 0)] = true
	recompute()
