extends RefCounted
## Le regole dell'economia, senza grafica.
## La usano sia il gioco (game.gd) sia il simulatore (tools/simulate.gd).

const B = preload("res://scripts/balance.gd")

const N4 := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

# --- Stato salvato ---
var coins := 0.0
var materials := 0.0
var coins_total := 0.0      # monete guadagnate in questa partita (serve per gli sblocchi)
var play_time := 0.0        # secondi di gioco
var buildings := {}         # Vector2i -> {"type": String, "level": int}
var districts := {}         # Vector2i -> true (quartieri comprati)
var spec_nodes := {}        # nodi di specializzazione comprati in questa città: id -> true

# --- Modificatori da prestige e regione (li imposta game.gd, non salvati qui) ---
var mods := {
	"prod": 1.0,             # moltiplica tutta la produzione
	"cost": 1.0,             # moltiplica i costi di edifici e potenziamenti
	"materials": 1.0,        # moltiplica i materiali
	"shop": 1.0,             # moltiplica le monete dei negozi
	"happiness": 0.0,        # si somma alla felicità di base
	"entrance_energy": 0.0,  # si somma all'energia dell'ingresso
	"start_coins": 0.0,      # monete in più all'inizio
	"blocked": [],           # quartieri che non esistono in questa regione
}

# --- Valori calcolati (non salvati) ---
var citizens := 0.0
var workers_needed := 0.0
var energy_prod := 0.0
var energy_use := 0.0
var happiness := 50.0
var coins_rate := 0.0       # monete al secondo
var materials_rate := 0.0   # materiali al secondo
var connected_roads := {}   # Vector2i -> true: strade collegate all'ingresso
var active := {}            # Vector2i -> true: edifici (non strade) che toccano una strada collegata
var powered := {}           # Vector2i -> bool: edifici che usano energia e sono nel raggio di una fonte
var energy_sources := []    # [pos, raggio] di ingresso e centrali attive
var group_size := {}        # Vector2i -> grandezza dell'isolato di edifici uguali
var house_happiness := {}   # Vector2i -> felicità di quella casa
var building_value := {}    # Vector2i -> numero principale (monete/s, materiali/s, abitanti, energia...)
var building_output := {}   # Vector2i -> testo breve con cosa produce
var building_notes := {}    # Vector2i -> Array di testi: bonus e malus attivi


func _init() -> void:
	reset()


func reset() -> void:
	coins = B.START_COINS + mods["start_coins"]
	materials = 0.0
	coins_total = 0.0
	play_time = 0.0
	buildings = {B.ENTRANCE: {"type": "strada", "level": 1}}
	districts = {Vector2i(0, 0): true}
	spec_nodes = {}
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


func district_exists(d: Vector2i) -> bool:
	return B.DISTRICT_COSTS.has(d) and not mods["blocked"].has(d)


func cell_unlocked(pos: Vector2i) -> bool:
	return in_grid(pos) and districts.has(district_of(pos))


func district_cost(d: Vector2i) -> float:
	return B.DISTRICT_COSTS.get(d, 0.0)


func buy_district(d: Vector2i) -> String:
	if districts.has(d):
		return tr("Quartiere già tuo")
	if not district_exists(d):
		return tr("In questa regione quel quartiere non esiste")
	var c := district_cost(d)
	if materials < c:
		return tr("Servono %d materiali") % ceili(c)
	materials -= c
	districts[d] = true
	recompute()
	return ""


func type_at(pos: Vector2i) -> String:
	if buildings.has(pos):
		return buildings[pos]["type"]
	return ""


# ---------------------------------------------------------------- edifici
func count_of(type: String) -> int:
	var n := 0
	for pos in buildings:
		if buildings[pos]["type"] == type:
			n += 1
	return n


func is_unlocked(type: String) -> bool:
	var d: Dictionary = B.BUILDINGS[type]
	if d.has("spec_node"):
		return spec_nodes.has(d["spec_node"])
	return coins_total >= d["unlock_total"]


# ---------------------------------------------------------------- specializzazioni
func spec_open() -> bool:
	return districts.size() >= B.SPEC_UNLOCK_DISTRICTS


func spec_points_left() -> int:
	return B.spec_points_earned(coins_total) - spec_nodes.size()


## Alberi in cui hai comprato almeno un nodo
func spec_trees_chosen() -> Array:
	var out: Array = []
	for id in spec_nodes:
		var t: String = B.SPEC_NODES[id]["tree"]
		if not out.has(t):
			out.append(t)
	return out


func spec_spent(tree: String) -> int:
	var n := 0
	for id in spec_nodes:
		if B.SPEC_NODES[id]["tree"] == tree:
			n += 1
	return n


## Look della città per quell'albero: 0 = nessuno, 3 = completo
func spec_stage(tree: String) -> int:
	var n := spec_spent(tree)
	var stage := 0
	for i in B.SPEC_LOOK_NODES.size():
		if n >= B.SPEC_LOOK_NODES[i]:
			stage = i + 1
	return stage


## Somma degli effetti dei nodi comprati (0.15 = +15%)
func spec_value(key: String) -> float:
	var v := 0.0
	for id in spec_nodes:
		v += float(B.SPEC_NODES[id]["effect"].get(key, 0.0))
	return v


func spec_can_buy(id: String) -> String:
	if not B.SPEC_NODES.has(id):
		return "?"
	if not spec_open():
		return tr("Si sblocca dopo il primo quartiere comprato")
	if spec_nodes.has(id):
		return tr("Già comprato")
	var n: Dictionary = B.SPEC_NODES[id]
	var chosen := spec_trees_chosen()
	if not chosen.has(n["tree"]) and chosen.size() >= B.SPEC_MAX_TREES:
		return tr("Hai già scelto 2 specializzazioni per questa città")
	var need: int = B.SPEC_TIER_NEED[n["tier"]]
	if spec_spent(n["tree"]) < need:
		return tr("Servono %d punti già spesi in questo albero") % need
	if spec_points_left() < 1:
		return tr("Nessun punto specializzazione disponibile")
	return ""


func spec_buy(id: String) -> String:
	var err := spec_can_buy(id)
	if err != "":
		return err
	spec_nodes[id] = true
	recompute()
	return ""


func next_build_cost(type: String) -> Vector2:
	return B.build_cost(type, count_of(type)) * mods["cost"]


func upgrade_cost_at(pos: Vector2i) -> Vector2:
	var b: Dictionary = buildings[pos]
	return B.upgrade_cost(b["type"], b["level"]) * mods["cost"]


func can_afford(cost: Vector2) -> bool:
	return coins >= cost.x and materials >= cost.y


func can_build(type: String, pos: Vector2i) -> String:
	if not is_unlocked(type):
		return tr("Non ancora sbloccato")
	if B.BUILDINGS[type].get("unique", false) and count_of(type) > 0:
		return tr("Puoi costruirne solo uno per città")
	if not cell_unlocked(pos):
		return tr("Quartiere non comprato")
	if buildings.has(pos):
		return tr("Lotto occupato")
	if type == "strada" and not _touches_connected_road(pos):
		return tr("La strada deve partire da una strada già collegata")
	if not can_afford(next_build_cost(type)):
		return tr("Risorse insufficienti")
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


func can_upgrade(pos: Vector2i) -> bool:
	return buildings.has(pos) and buildings[pos]["level"] < B.max_level(buildings[pos]["type"])


func upgrade(pos: Vector2i) -> String:
	if not buildings.has(pos):
		return tr("Nessun edificio")
	if not can_upgrade(pos):
		return tr("Livello massimo")
	var b: Dictionary = buildings[pos]
	var c := upgrade_cost_at(pos)
	if not can_afford(c):
		return tr("Risorse insufficienti")
	coins -= c.x
	materials -= c.y
	b["level"] += 1
	recompute()
	return ""


func move(from: Vector2i, to: Vector2i) -> String:
	# spostare è gratis: sbagliare la disposizione non punisce
	if not buildings.has(from):
		return tr("Nessun edificio")
	if buildings[from]["type"] == "strada":
		return tr("Le strade non si spostano: usa la ruspa")
	if not cell_unlocked(to):
		return tr("Quartiere non comprato")
	if buildings.has(to):
		return tr("Lotto occupato")
	buildings[to] = buildings[from]
	buildings.erase(from)
	recompute()
	return ""


func remove_road(pos: Vector2i) -> String:
	# togliere una strada restituisce tutto quello che è costato
	if type_at(pos) != "strada":
		return tr("Qui non c'è una strada")
	if pos == B.ENTRANCE:
		return tr("L'ingresso della città non si può togliere")
	var refund: Vector2 = B.build_cost("strada", 0) * mods["cost"]
	if buildings[pos]["level"] >= 2:
		refund += B.upgrade_cost("strada", 1) * mods["cost"]
	coins += refund.x
	materials += refund.y
	buildings.erase(pos)
	recompute()
	return ""


# ---------------------------------------------------------------- calcolo produzione
static func _dist(a: Vector2i, b: Vector2i) -> int:
	# distanza "a quadrati": i lotti in diagonale contano come vicini
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


func _touches_connected_road(pos: Vector2i) -> bool:
	for n in N4:
		if connected_roads.has(pos + n):
			return true
	return false


func _compute_roads() -> void:
	# strade collegate all'ingresso (lato con lato)
	connected_roads = {}
	if type_at(B.ENTRANCE) != "strada":
		return
	var queue: Array = [B.ENTRANCE]
	connected_roads[B.ENTRANCE] = true
	var i := 0
	while i < queue.size():
		var c: Vector2i = queue[i]
		i += 1
		for n in N4:
			var p: Vector2i = c + n
			if not connected_roads.has(p) and type_at(p) == "strada":
				connected_roads[p] = true
				queue.append(p)


func _compute_groups() -> void:
	# isolati: edifici dello stesso tipo attaccati lato con lato
	group_size = {}
	for start in buildings:
		var t: String = buildings[start]["type"]
		if t == "strada" or group_size.has(start):
			continue
		var members: Array = [start]
		var seen := {start: true}
		var i := 0
		while i < members.size():
			var c: Vector2i = members[i]
			i += 1
			for n in N4:
				var p: Vector2i = c + n
				if not seen.has(p) and type_at(p) == t:
					seen[p] = true
					members.append(p)
		for m in members:
			group_size[m] = members.size()


func _group_mult(pos: Vector2i) -> float:
	return 1.0 + B.GROUP_BONUS if group_size.get(pos, 1) >= B.GROUP_SIZE else 1.0


func _customers(pos: Vector2i, max_steps: int) -> int:
	# case attive raggiungibili dal negozio percorrendo al massimo max_steps lotti di strada
	var dist := {}
	var queue: Array = []
	for n in N4:
		var p: Vector2i = pos + n
		if connected_roads.has(p):
			dist[p] = 1
			queue.append(p)
	var i := 0
	while i < queue.size():
		var c: Vector2i = queue[i]
		i += 1
		if dist[c] >= max_steps:
			continue
		for n in N4:
			var p: Vector2i = c + n
			if connected_roads.has(p) and not dist.has(p):
				dist[p] = dist[c] + 1
				queue.append(p)
	var houses := {}
	for c in dist:
		for n in N4:
			var p: Vector2i = c + n
			if active.has(p) and buildings[p]["type"] == "casa":
				houses[p] = true
	return houses.size()


func _touches_viale(pos: Vector2i) -> bool:
	for n in N4:
		var p: Vector2i = pos + n
		if connected_roads.has(p) and buildings[p]["level"] >= 2:
			return true
	return false


static func _pct(f: float) -> String:
	return "%+d%%" % roundi((f - 1.0) * 100.0)


func recompute() -> void:
	_compute_roads()
	_compute_groups()
	active = {}
	for pos in buildings:
		if buildings[pos]["type"] != "strada" and _touches_connected_road(pos):
			active[pos] = true

	citizens = 0.0
	workers_needed = 0.0
	energy_prod = 0.0
	energy_use = 0.0
	powered = {}
	energy_sources = []
	house_happiness = {}
	building_value = {}
	building_output = {}
	building_notes = {}

	# 1) abitanti, lavoratori, fonti di energia
	if connected_roads.has(B.ENTRANCE):
		energy_sources.append([B.ENTRANCE, B.ENTRANCE_ENERGY_RADIUS])
		energy_prod += B.ENTRANCE_ENERGY + mods["entrance_energy"] + spec_value("entrance_energy")
	for pos in active:
		var b: Dictionary = buildings[pos]
		var d: Dictionary = B.BUILDINGS[b["type"]]
		var lm := B.level_mult(b["level"])
		var gm := _group_mult(pos)
		var notes: Array = []
		if gm > 1.0:
			notes.append(tr("%s: isolato di %d edifici uguali") % [_pct(gm), group_size[pos]])
		building_notes[pos] = notes
		workers_needed += d.get("workers", 0.0) * b["level"]
		if d.has("citizens"):
			var v: float = d["citizens"] * lm * gm * (1.0 + spec_value("citizens"))
			citizens += v
			building_value[pos] = v
		if d.has("energy"):
			var v: float = d["energy"] * lm * gm * (1.0 + spec_value("energy"))
			energy_prod += v
			energy_sources.append([pos, d["energy_radius"]])
			building_value[pos] = v
			building_output[pos] = tr("+%d energia entro %d lotti") % [roundi(v), d["energy_radius"]]

	# 2) chi usa energia è coperto da una fonte?
	for pos in active:
		var b: Dictionary = buildings[pos]
		var d: Dictionary = B.BUILDINGS[b["type"]]
		if d.get("energy_use", 0.0) <= 0.0:
			continue
		var covered := false
		for s in energy_sources:
			if _dist(pos, s[0]) <= s[1]:
				covered = true
				break
		powered[pos] = covered
		if covered:
			energy_use += d["energy_use"] * b["level"]
		else:
			building_notes[pos].append(tr("%s: fuori dal raggio di ogni centrale") % _pct(B.UNPOWERED_MULT))

	# 3) felicità di ogni casa (parchi vicini +, industrie e centrali vicine -)
	var total_h := 0.0
	var park_mult := 1.0 + spec_value("park")
	var unhappy_mult := maxf(0.0, 1.0 + spec_value("unhappiness"))
	for pos in active:
		if buildings[pos]["type"] != "casa":
			continue
		var h: float = B.BASE_HAPPINESS + mods["happiness"] + spec_value("happiness")
		var plus := 0.0
		var minus := 0.0
		for dx in range(-2, 3):
			for dy in range(-2, 3):
				var o: Vector2i = pos + Vector2i(dx, dy)
				if o == pos or not active.has(o):
					continue
				var ob: Dictionary = buildings[o]
				var od: Dictionary = B.BUILDINGS[ob["type"]]
				var dist := _dist(pos, o)
				if od.has("happiness") and dist <= od["happiness_radius"]:
					plus += od["happiness"] * (1.0 + 0.1 * (ob["level"] - 1)) * _group_mult(o) * park_mult
				if od.has("unhappiness") and dist <= od["unhappiness_radius"]:
					minus += od["unhappiness"] * unhappy_mult
		h = clampf(h + plus - minus, 0.0, 100.0)
		house_happiness[pos] = h
		total_h += h
		if plus > 0.0:
			building_notes[pos].append(tr("+%d felicità: parchi vicini") % roundi(plus))
		if minus > 0.0:
			building_notes[pos].append(tr("-%d felicità: industrie o centrali vicine") % roundi(minus))
		building_output[pos] = tr("%d abitanti, felicità %d") % [roundi(building_value[pos]), roundi(h)]
	happiness = total_h / house_happiness.size() if house_happiness.size() > 0 else B.BASE_HAPPINESS

	# 4) moltiplicatori globali
	var hm := B.happiness_mult(happiness)
	var em := B.energy_mult(energy_prod, energy_use)
	var wm := B.workers_mult(citizens, workers_needed)

	# 5) produzione
	var prod: float = mods["prod"] * (1.0 + spec_value("prod"))
	coins_rate = citizens * B.TAX_PER_CITIZEN * (1.0 + spec_value("tax")) * hm * prod
	materials_rate = 0.0
	for pos in active:
		var b: Dictionary = buildings[pos]
		var d: Dictionary = B.BUILDINGS[b["type"]]
		var lm := B.level_mult(b["level"])
		var gm := _group_mult(pos)
		var notes: Array = building_notes[pos]
		var pm := 1.0
		if powered.has(pos):
			pm = em if powered[pos] else B.UNPOWERED_MULT
		if d.has("coins"):
			var f := 1.0
			var cust := _customers(pos, d["customer_range"])
			if cust > 0:
				var cf: float = 1.0 + (d["customer_bonus"] + spec_value("customers")) * cust
				f *= cf
				notes.append(tr("%s: %d case raggiungibili per strada") % [_pct(cf), cust])
			var rivals := 0
			var r: int = d["competition_radius"]
			for dx in range(-r, r + 1):
				for dy in range(-r, r + 1):
					var o: Vector2i = pos + Vector2i(dx, dy)
					if o != pos and active.has(o) and buildings[o]["type"] == b["type"]:
						rivals += 1
			if rivals > 0:
				var rf: float = maxf(d["competition_min"], 1.0 - d["competition_malus"] * rivals)
				f *= rf
				notes.append(tr("%s: %d negozi concorrenti vicini") % [_pct(rf), rivals])
			if _touches_viale(pos):
				var vb: float = 1.0 + B.VIALE_SHOP_BONUS + spec_value("viale")
				f *= vb
				notes.append(tr("%s: tocca un viale") % _pct(vb))
			var v: float = d["coins"] * lm * gm * f * wm * pm * hm * prod * mods["shop"] * (1.0 + spec_value("shop"))
			coins_rate += v
			building_value[pos] = v
			building_output[pos] = tr("%.2f monete/s") % v
		if d.has("materials"):
			var f := 1.0
			var mates := 0
			for dx in range(-1, 2):
				for dy in range(-1, 2):
					var o: Vector2i = pos + Vector2i(dx, dy)
					if o != pos and active.has(o) and buildings[o]["type"] == b["type"]:
						mates += 1
			if mates > 0:
				var mf: float = 1.0 + (d["cluster_bonus"] + spec_value("cluster")) * mates
				f *= mf
				notes.append(tr("%s: zona industriale (%d vicine)") % [_pct(mf), mates])
			var v: float = d["materials"] * lm * gm * f * wm * pm * hm * prod * mods["materials"] * (1.0 + spec_value("materials"))
			materials_rate += v
			building_value[pos] = v
			building_output[pos] = tr("%.2f materiali/s") % v
		if d.has("happiness"):
			var v: float = d["happiness"] * (1.0 + 0.1 * (b["level"] - 1)) * gm
			building_value[pos] = v
			building_output[pos] = tr("+%.1f felicità alle case entro %d lotti") % [v, d["happiness_radius"]]

	# 6) edifici non collegati
	for pos in buildings:
		var t: String = buildings[pos]["type"]
		if t == "strada":
			if connected_roads.has(pos):
				building_output[pos] = tr("Collegata all'ingresso")
			else:
				building_output[pos] = tr("Non collegata all'ingresso")
		elif not active.has(pos):
			building_value[pos] = 0.0
			building_output[pos] = tr("Fermo")
			building_notes[pos] = [tr("Non tocca una strada collegata all'ingresso: non produce")]


func multipliers() -> Dictionary:
	return {
		"felicità": B.happiness_mult(happiness),
		"energia": B.energy_mult(energy_prod, energy_use),
		"lavoratori": B.workers_mult(citizens, workers_needed),
	}


# ---------------------------------------------------------------- anteprima
## Quanto renderebbe un edificio nuovo di quel tipo in quei lotti.
## Prova a piazzarlo, ricalcola, legge il risultato e lo toglie.
## Restituisce pos -> {"value": float, "notes": Array}
func preview(type: String, cells: Array) -> Dictionary:
	var out := {}
	for pos in cells:
		if buildings.has(pos) or not cell_unlocked(pos):
			continue
		buildings[pos] = {"type": type, "level": 1}
		recompute()
		if type == "strada":
			var ok := connected_roads.has(pos)
			out[pos] = {"value": 1.0 if ok else 0.0,
				"notes": [tr("Collegata all'ingresso")] if ok else [tr("Non collegata: allungala fino a una strada collegata")]}
		else:
			out[pos] = {"value": building_value.get(pos, 0.0), "notes": building_notes.get(pos, []).duplicate()}
		buildings.erase(pos)
	recompute()
	return out


func value_text(type: String, v: float) -> String:
	if type == "strada":
		return tr("collegata") if v > 0.0 else tr("non collegata")
	var d: Dictionary = B.BUILDINGS[type]
	if d.has("citizens"):
		return tr("%d abitanti") % roundi(v)
	if d.has("coins"):
		return tr("%.2f monete/s") % v
	if d.has("materials"):
		return tr("%.2f materiali/s") % v
	if d.has("energy"):
		return tr("+%d energia") % roundi(v)
	if d.has("happiness"):
		return tr("+%.1f felicità") % v
	return ""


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
		"version": B.SAVE_VERSION,
		"coins": coins, "materials": materials, "coins_total": coins_total,
		"play_time": play_time, "buildings": bl, "districts": dl,
		"spec": spec_nodes.keys(),
	}


## Restituisce false se il salvataggio è di una versione vecchia (si riparte da zero).
func from_dict(data: Dictionary) -> bool:
	reset()
	if int(data.get("version", 1)) != B.SAVE_VERSION:
		return false
	coins = data.get("coins", coins)
	materials = data.get("materials", 0.0)
	coins_total = data.get("coins_total", 0.0)
	play_time = data.get("play_time", 0.0)
	buildings = {}
	var bl: Dictionary = data.get("buildings", {})
	for k in bl:
		var b: Dictionary = bl[k]
		var p := _pos(k)
		if B.BUILDINGS.has(b.get("type", "")) and in_grid(p):
			buildings[p] = {"type": b["type"], "level": int(b.get("level", 1))}
	buildings[B.ENTRANCE] = buildings.get(B.ENTRANCE, {"type": "strada", "level": 1})
	buildings[B.ENTRANCE]["type"] = "strada"
	districts = {}
	for k in data.get("districts", ["0,0"]):
		districts[_pos(k)] = true
	districts[Vector2i(0, 0)] = true
	spec_nodes = {}
	for id in data.get("spec", []):
		if B.SPEC_NODES.has(id):
			spec_nodes[id] = true
	recompute()
	return true
