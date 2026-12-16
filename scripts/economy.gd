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
var spec_start := -1.0      # monete totali quando si sono aperte le specializzazioni (-1 = non ancora)
var branches := {}          # tipo di edificio -> [gradi ramo 1, ramo 2, ramo 3] (valgono per tutti gli edifici del tipo)
var legacy_refund := Vector2.ZERO   # rimborso dei vecchi livelli trovati nel salvataggio (lo mostra game.gd)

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
	"no_competition": false, # regola della regione: i negozi non si fanno concorrenza
	"cluster_mult": 1.0,     # regola della regione: moltiplica il bonus zona industriale
	"group_size": B.GROUP_SIZE,  # regola della regione: edifici uguali che servono per un isolato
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
	spec_start = -1.0
	branches = {}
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
	if spec_start < 0.0 and spec_open():
		spec_start = coins_total
	recompute()
	return ""


## Quartieri che esistono in questa regione (4, in Montagna 3)
func districts_total() -> int:
	var n := 0
	for d in B.DISTRICT_COSTS:
		if district_exists(d):
			n += 1
	return n


## Il prestige si sblocca quando hai comprato tutti i quartieri della regione
func prestige_ready() -> bool:
	return districts.size() >= districts_total()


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
	return maxi(0, B.spec_points_earned(coins_total, spec_start) - spec_nodes.size())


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
		return tr("Si aprono quando compri un nuovo quartiere")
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


# ---------------------------------------------------------------- rami di potenziamento
func has_branches(type: String) -> bool:
	return B.BRANCHES.has(type)


func branch_grade(type: String, i: int) -> int:
	return int(branches.get(type, [0, 0, 0])[i])


func branch_total(type: String) -> int:
	var n := 0
	for g in branches.get(type, []):
		n += int(g)
	return n


## Rami arrivati al grado massimo (per l'aspetto dell'edificio)
func branches_completed(type: String) -> Array:
	var out: Array = []
	for i in B.BRANCHES.get(type, []).size():
		if branch_grade(type, i) >= B.BRANCH_GRADES:
			out.append(i)
	return out


## Somma degli effetti dei rami di quel tipo per una statistica
func bval(type: String, stat: String) -> float:
	var v := 0.0
	var brs: Array = B.BRANCHES.get(type, [])
	for i in brs.size():
		if brs[i]["stat"] == stat:
			v += brs[i]["step"] * branch_grade(type, i)
	return v


## Lavoratori ed energia crescono con i gradi comprati di quel tipo
func upkeep(type: String) -> float:
	return 1.0 + B.BRANCH_UPKEEP * branch_total(type)


func branch_cost(type: String, i: int) -> Vector2:
	return B.branch_cost(type, mini(branch_grade(type, i), B.BRANCH_GRADES - 1)) * mods["cost"]


func can_buy_branch(type: String, i: int) -> String:
	if not has_branches(type) or i < 0 or i >= B.BRANCHES[type].size():
		return "?"
	if branch_grade(type, i) >= B.BRANCH_GRADES:
		return tr("Ramo completo")
	if not can_afford(branch_cost(type, i)):
		return tr("Risorse insufficienti")
	return ""


func buy_branch(type: String, i: int) -> String:
	var err := can_buy_branch(type, i)
	if err != "":
		return err
	var c := branch_cost(type, i)
	coins -= c.x
	materials -= c.y
	var g: Array = branches.get(type, [0, 0, 0]).duplicate()
	g[i] = int(g[i]) + 1
	branches[type] = g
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


func remove_refund(pos: Vector2i) -> Vector2:
	# rimborso completo: per gli edifici è il costo dell'ultimo costruito di quel tipo,
	# così ricostruirlo costa esattamente quanto restituito
	if not buildings.has(pos):
		return Vector2.ZERO
	var type: String = buildings[pos]["type"]
	if type == "strada":
		var r: Vector2 = B.build_cost("strada", 0) * mods["cost"]
		if buildings[pos]["level"] >= 2:
			r += B.upgrade_cost("strada", 1) * mods["cost"]
		return r
	return B.build_cost(type, maxi(count_of(type) - 1, 0)) * mods["cost"]


func remove_at(pos: Vector2i) -> String:
	# togliere strade o edifici (anche quelli unici) restituisce tutto quello che sono costati
	if not buildings.has(pos):
		return tr("Qui non c'è niente da togliere")
	if pos == B.ENTRANCE:
		return tr("L'ingresso della città non si può togliere")
	var refund := remove_refund(pos)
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
	return 1.0 + B.GROUP_BONUS if group_size.get(pos, 1) >= mods.get("group_size", B.GROUP_SIZE) else 1.0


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
	# case nel raggio di una torre dell'acqua con il ramo "case più grandi"
	var near_cit := {}
	var tower_bonus := bval("torre_acqua", "near_citizens")
	if tower_bonus > 0.0:
		for tp in active:
			if buildings[tp]["type"] == "torre_acqua":
				var tr_r: int = B.BUILDINGS["torre_acqua"]["happiness_radius"] + int(bval("torre_acqua", "radius"))
				for hp in active:
					if buildings[hp]["type"] == "casa" and _dist(hp, tp) <= tr_r:
						near_cit[hp] = true
	for pos in active:
		var b: Dictionary = buildings[pos]
		var t: String = b["type"]
		var d: Dictionary = B.BUILDINGS[t]
		var gm := _group_mult(pos)
		var notes: Array = []
		if gm > 1.0:
			notes.append(tr("%s: isolato di %d edifici uguali") % [_pct(gm), group_size[pos]])
		building_notes[pos] = notes
		workers_needed += d.get("workers", 0.0) * upkeep(t)
		if d.has("citizens"):
			var v: float = d["citizens"] * gm * (1.0 + spec_value("citizens")) * (1.0 + bval(t, "citizens"))
			if near_cit.has(pos):
				v *= 1.0 + tower_bonus
				notes.append(tr("%s: torre dell'acqua vicina") % _pct(1.0 + tower_bonus))
			citizens += v
			building_value[pos] = v
		if d.has("energy"):
			var v: float = d["energy"] * gm * (1.0 + spec_value("energy")) * (1.0 + bval(t, "energy"))
			var r: int = d["energy_radius"] + int(bval(t, "radius"))
			energy_prod += v
			energy_sources.append([pos, r])
			building_value[pos] = v
			building_output[pos] = tr("+%d energia entro %d lotti") % [roundi(v), r]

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
			energy_use += d["energy_use"] * upkeep(b["type"])
		else:
			building_notes[pos].append(tr("%s: senza energia (fuori dal raggio di centrali e ingresso)") % _pct(B.UNPOWERED_MULT))

	# 3) felicità di ogni casa (parchi vicini +, industrie e centrali vicine -)
	#    si parte dalle fonti (poche) e si aggiunge alle case nel loro raggio
	var park_mult := 1.0 + spec_value("park")
	var unhappy_mult := maxf(0.0, 1.0 + spec_value("unhappiness"))
	var plus := {}
	var minus := {}
	for o in active:
		var ot: String = buildings[o]["type"]
		var od: Dictionary = B.BUILDINGS[ot]
		var hv := 0.0
		var hr := 0
		if od.has("happiness"):
			hv = (od["happiness"] + bval(ot, "happiness")) * _group_mult(o) * park_mult
			hr = od["happiness_radius"] + int(bval(ot, "radius"))
		elif bval(ot, "near_happiness") > 0.0:
			hv = bval(ot, "near_happiness")
			hr = B.SOLAR_HAPPINESS_RADIUS
		var uv := 0.0
		var ur := 0
		if od.has("unhappiness"):
			uv = maxf(0.0, od["unhappiness"] - bval(ot, "unhappiness_less")) * unhappy_mult
			ur = od["unhappiness_radius"]
		if hv <= 0.0 and uv <= 0.0:
			continue
		var r := maxi(hr, ur)
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				var hp: Vector2i = o + Vector2i(dx, dy)
				if hp == o or not active.has(hp) or buildings[hp]["type"] != "casa":
					continue
				var dist := _dist(hp, o)
				if hv > 0.0 and dist <= hr:
					plus[hp] = plus.get(hp, 0.0) + hv
				if uv > 0.0 and dist <= ur:
					minus[hp] = minus.get(hp, 0.0) + uv
	var total_h := 0.0
	var own_h := bval("casa", "own_happiness")
	for pos in active:
		if buildings[pos]["type"] != "casa":
			continue
		var p_v: float = plus.get(pos, 0.0)
		var m_v: float = minus.get(pos, 0.0)
		var h: float = B.BASE_HAPPINESS + mods["happiness"] + spec_value("happiness") + own_h
		h = clampf(h + p_v - m_v, 0.0, 100.0)
		house_happiness[pos] = h
		total_h += h
		if p_v > 0.0:
			building_notes[pos].append(tr("+%d felicità: parchi e servizi vicini") % roundi(p_v))
		if m_v > 0.0:
			building_notes[pos].append(tr("-%d felicità: industrie o centrali vicine") % roundi(m_v))
		building_output[pos] = tr("%d abitanti, felicità %d") % [roundi(building_value[pos]), roundi(h)]
	happiness = total_h / house_happiness.size() if house_happiness.size() > 0 else B.BASE_HAPPINESS

	# 4) moltiplicatori globali
	var hm := B.happiness_mult(happiness)
	var em := B.energy_mult(energy_prod, energy_use)
	var wm := B.workers_mult(citizens, workers_needed)

	# 5) produzione
	var prod: float = mods["prod"] * (1.0 + spec_value("prod"))
	# case felici: con "happy_tax" (specializzazione ecologica) pagano più tasse sopra felicità 50
	var happy_tax := 1.0 + spec_value("happy_tax") * maxf(0.0, (happiness - 50.0) / 50.0)
	coins_rate = citizens * B.TAX_PER_CITIZEN * (1.0 + spec_value("tax") + bval("casa", "tax")) * happy_tax * hm * prod
	materials_rate = 0.0
	for pos in active:
		var b: Dictionary = buildings[pos]
		var t: String = b["type"]
		var d: Dictionary = B.BUILDINGS[t]
		var gm := _group_mult(pos)
		var notes: Array = building_notes[pos]
		var pm := 1.0
		if powered.has(pos):
			pm = em if powered[pos] else B.UNPOWERED_MULT
		# moltiplicatori della città che toccano chi produce monete o materiali: li si scrive tra i bonus e malus
		if d.has("coins") or d.has("materials"):
			if powered.get(pos, false) and em < 0.995:
				notes.append(tr("%s: in città si usa più energia di quella prodotta") % _pct(em))
			if wm < 0.995:
				notes.append(tr("%s: mancano lavoratori (servono più abitanti)") % _pct(wm))
			if absf(hm - 1.0) >= 0.005:
				notes.append(tr("%s: felicità media della città") % _pct(hm))
		if d.has("coins"):
			var f := 1.0
			var cust := _customers(pos, d["customer_range"] + int(bval(t, "customer_range")))
			if cust > 0:
				var cf: float = 1.0 + (d["customer_bonus"] + spec_value("customers") + bval(t, "customer_bonus")) * cust
				f *= cf
				notes.append(tr("%s: case raggiungibili per strada: %d") % [_pct(cf), cust])
			var rivals := 0
			var r: int = d["competition_radius"]
			for dx in range(-r, r + 1):
				for dy in range(-r, r + 1):
					var o: Vector2i = pos + Vector2i(dx, dy)
					if o != pos and active.has(o) and buildings[o]["type"] == b["type"]:
						rivals += 1
			if rivals > 0 and not mods.get("no_competition", false) and d["competition_malus"] - bval(t, "competition_less") > 0.0001:
				var cm: float = maxf(0.0, d["competition_malus"] - bval(t, "competition_less"))
				var rf: float = maxf(d["competition_min"], 1.0 - cm * rivals)
				f *= rf
				notes.append(tr("%s: negozi concorrenti vicini: %d") % [_pct(rf), rivals])
			if _touches_viale(pos):
				var vb: float = 1.0 + B.VIALE_SHOP_BONUS + spec_value("viale")
				f *= vb
				notes.append(tr("%s: tocca un viale") % _pct(vb))
			var v: float = d["coins"] * (1.0 + bval(t, "coins")) * gm * f * wm * pm * hm * prod * mods["shop"] * (1.0 + spec_value("shop"))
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
				var mf: float = 1.0 + (d["cluster_bonus"] + spec_value("cluster") + bval(t, "cluster")) * mods.get("cluster_mult", 1.0) * mates
				f *= mf
				notes.append(tr("%s: zona industriale (%d vicine)") % [_pct(mf), mates])
			var v: float = d["materials"] * (1.0 + bval(t, "materials")) * gm * f * wm * pm * hm * prod * mods["materials"] * (1.0 + spec_value("materials"))
			materials_rate += v
			building_value[pos] = v
			building_output[pos] = tr("%.2f materiali/s") % v
			var goods := bval(t, "goods_coins")
			if goods > 0.0:
				var gc: float = goods * wm * pm * hm * prod
				coins_rate += gc
				notes.append(tr("+%.1f monete/s dalle merci") % gc)
		if d.has("happiness"):
			var v: float = (d["happiness"] + bval(t, "happiness")) * gm
			building_value[pos] = v
			building_output[pos] = tr("+%.1f felicità alle case entro %d lotti") % [v, d["happiness_radius"] + int(bval(t, "radius"))]
			var vis := bval(t, "visitor_coins")
			if vis > 0.0:
				var vc: float = vis * hm * prod
				coins_rate += vc
				notes.append(tr("+%.1f monete/s dai visitatori") % vc)

	# energia in avanzo venduta (ramo "Energia in vendita" della centrale)
	var sell := bval("centrale", "surplus_coins")
	if sell > 0.0 and count_of("centrale") > 0 and energy_prod > energy_use:
		var sc: float = (energy_prod - energy_use) / 10.0 * sell * hm * prod
		coins_rate += sc
		for pos in active:
			if buildings[pos]["type"] == "centrale":
				building_notes[pos].append(tr("+%.1f monete/s in tutto dall'energia in avanzo venduta") % sc)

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
		"spec": spec_nodes.keys(), "spec_start": spec_start,
		"branches": branches,
	}


## Restituisce false se il salvataggio è di una versione vecchia (si riparte da zero).
func from_dict(data: Dictionary) -> bool:
	reset()
	legacy_refund = Vector2.ZERO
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
			var lvl := int(b.get("level", 1))
			if b["type"] != "strada" and lvl > 1:
				# vecchi livelli (prima dei rami): si restituisce quello che sono costati
				for l in range(1, lvl):
					legacy_refund += B.upgrade_cost(b["type"], l) * mods["cost"]
				lvl = 1
			buildings[p] = {"type": b["type"], "level": mini(lvl, B.max_level(b["type"]))}
	buildings[B.ENTRANCE] = buildings.get(B.ENTRANCE, {"type": "strada", "level": 1})
	buildings[B.ENTRANCE]["type"] = "strada"
	districts = {}
	for k in data.get("districts", ["0,0"]):
		districts[_pos(k)] = true
	districts[Vector2i(0, 0)] = true
	branches = {}
	var brd = data.get("branches", {})
	if typeof(brd) == TYPE_DICTIONARY:
		for t in brd:
			if B.BRANCHES.has(t) and typeof(brd[t]) == TYPE_ARRAY and brd[t].size() == 3:
				branches[t] = [clampi(int(brd[t][0]), 0, B.BRANCH_GRADES), clampi(int(brd[t][1]), 0, B.BRANCH_GRADES), clampi(int(brd[t][2]), 0, B.BRANCH_GRADES)]
	coins += legacy_refund.x
	materials += legacy_refund.y
	spec_nodes = {}
	for id in data.get("spec", []):
		if B.SPEC_NODES.has(id):
			spec_nodes[id] = true
	# salvataggi di prima: i punti si contano da adesso
	spec_start = float(data.get("spec_start", coins_total if spec_open() else -1.0))
	recompute()
	return true
