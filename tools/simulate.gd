extends SceneTree
## Simulatore: gioca da solo con una strategia semplice e stampa quando
## succedono le cose (sblocchi, quartieri, ritmo di crescita).
## Serve a vedere in pochi secondi l'effetto di un cambio in balance.gd.
## Fa anche il prestige: quando la città smette di crescere ne fonda una nuova (sempre in pianura).
## NON usa i minigiochi (verifica che il gioco sia piacevole anche senza).
##
## Uso (da terminale, nella cartella del progetto):
##   godot --headless --script res://tools/simulate.gd
## Su Windows sostituisci "godot" con il percorso dell'eseguibile di Godot,
## per esempio: Godot_v4.7-stable_win64_console.exe --headless --path . --script res://tools/simulate.gd

const Economy = preload("res://scripts/economy.gd")
const B = preload("res://scripts/balance.gd")

const SIM_HOURS := 8.0
const STEP := 1.0  # secondi simulati per passo
# Prestige: dopo i quartieri richiesti, si rifonda la città quando la crescita rallenta
# (meno del 3% in 10 minuti). I punti si spendono nell'albero (prima produzione, poi costi, poi materiali).
const PRESTIGE_STALL := 0.03

var eco: Economy
var _seen := {}
var _city := 1
var _city_start := 0.0
var _points := 0
var _tree := {}
var _rate_10min_ago := 0.0


func _init() -> void:
	eco = Economy.new()
	var csv := FileAccess.open("user://simulazione.csv", FileAccess.WRITE)
	if csv:
		csv.store_line("minuti;monete_al_sec;materiali_al_sec;monete_totali;abitanti;felicita;edifici;quartieri")
	print("Simulazione di %.0f ore di gioco senza minigiochi" % SIM_HOURS)
	var t := 0.0
	while t < SIM_HOURS * 3600.0:
		eco.tick(STEP)
		t += STEP
		# fino a 5 acquisti per secondo simulato
		for i in 5:
			if not _act():
				break
		_check_events(t)
		if int(t) % 600 == 0:
			_maybe_prestige(t)
		if int(t) % 300 == 0:
			if csv:
				csv.store_line("%.0f;%.2f;%.2f;%.0f;%.0f;%.0f;%d;%d" % [t / 60.0, eco.coins_rate, eco.materials_rate, eco.coins_total, eco.citizens, eco.happiness, eco.buildings.size(), eco.districts.size()])
			if int(t) % 1800 == 0:
				print("[%s] monete/s %.1f  materiali/s %.2f  abitanti %d  felicità %d  edifici %d" % [_t(t), eco.coins_rate, eco.materials_rate, eco.citizens, eco.happiness, eco.buildings.size()])
	print("Risultati salvati in ", ProjectSettings.globalize_path("user://simulazione.csv"))
	quit()


func _maybe_prestige(t: float) -> void:
	var stalled := _rate_10min_ago > 0.0 and eco.coins_rate < _rate_10min_ago * (1.0 + PRESTIGE_STALL)
	_rate_10min_ago = eco.coins_rate
	if eco.districts.size() < B.PRESTIGE_UNLOCK_DISTRICTS or not stalled:
		return
	var gain := B.prestige_gain(eco.coins_total)
	print("[%s] PRESTIGE città %d dopo %s: monete totali %s, monete/s %.1f, +%d punti" % [
		_t(t), _city, _t(t - _city_start), _num(eco.coins_total), eco.coins_rate, gain])
	_points += gain
	_city += 1
	_city_start = t
	_rate_10min_ago = 0.0
	for node in ["produzione", "costi", "materiali"]:
		while true:
			var lvl: int = _tree.get(node, 0)
			if lvl >= B.PRESTIGE_TREE[node]["max"] or _points < B.tree_cost(node, lvl):
				break
			_points -= B.tree_cost(node, lvl)
			_tree[node] = lvl + 1
	eco.mods["prod"] = 1.0 + B.PRESTIGE_TREE["produzione"]["value"] * _tree.get("produzione", 0) / 100.0
	eco.mods["cost"] = maxf(0.1, 1.0 - B.PRESTIGE_TREE["costi"]["value"] * _tree.get("costi", 0) / 100.0)
	eco.mods["materials"] = 1.0 + B.PRESTIGE_TREE["materiali"]["value"] * _tree.get("materiali", 0) / 100.0
	print("           albero: %s" % str(_tree))
	eco.reset()
	_seen = {}


static func _num(v: float) -> String:
	if v >= 1e6:
		return "%.1fM" % (v / 1e6)
	if v >= 1e3:
		return "%.0fK" % (v / 1e3)
	return "%.0f" % v


func _t(sec: float) -> String:
	return "%dh%02dm" % [int(sec) / 3600, (int(sec) % 3600) / 60]


func _event(key: String, t: float, text: String) -> void:
	if not _seen.has(key):
		_seen[key] = true
		print("[%s] (città %d, %s) %s" % [_t(t), _city, _t(t - _city_start), text])


func _check_events(t: float) -> void:
	for type in B.BUILD_ORDER:
		if type == "strada":
			continue
		if eco.is_unlocked(type) and B.BUILDINGS[type]["unlock_total"] > 0.0:
			_event("unlock_" + type, t, "Sbloccato: " + B.BUILDINGS[type]["name"])
		if eco.count_of(type) > 0:
			_event("first_" + type, t, "Primo edificio: " + B.BUILDINGS[type]["name"])
	if eco.coins_total >= B.MINIGAMES["pacchi"]["unlock"]:
		_event("minigame", t, "Sbloccato il primo minigioco")
	for d in eco.districts:
		_event("district_%s" % d, t, "Quartiere comprato: %s" % d)
	for type in eco.branches:
		for i in eco.branches_completed(type):
			_event("br_%s_%d" % [type, i], t, "Ramo completo: %s - %s" % [B.BUILDINGS[type]["name"], B.BRANCHES[type][i]["name"]])


# ---------------------------------------------------------------- strategia
# Regole semplici, non ottimali: un giocatore vero può fare meglio o peggio.
# Strade: una colonna a x = 0 e una riga ogni 3 (le righe dell'ingresso),
# costruite man mano che servono lotti liberi.

func _is_road_plan(p: Vector2i) -> bool:
	return p.x == 0 or posmod(p.y - B.ENTRANCE.y, 3) == 0


func _act() -> bool:
	# 1) quartiere nuovo se ci sono pochi lotti liberi
	if _free_cells().size() < 3 and _next_road() == Vector2i(-1, -1):
		for d in B.DISTRICT_COSTS:
			if not eco.districts.has(d) and eco.materials >= eco.district_cost(d):
				return eco.buy_district(d) == ""
	# 2) priorità: prima segheria, lavoratori, energia, felicità.
	#    Se la priorità non si può pagare si aspetta, tranne quando mancano
	#    materiali e non se ne producono (altrimenti si aspetterebbe per sempre).
	var priorities := [
		[eco.is_unlocked("segheria") and eco.count_of("segheria") == 0, "segheria"],
		[eco.workers_needed >= eco.citizens * 0.9, "casa"],
		[eco.is_unlocked("centrale") and _unpowered() > 0, "centrale"],
		[eco.is_unlocked("centrale") and eco.energy_use >= eco.energy_prod * 0.9, "centrale"],
		[eco.is_unlocked("parco") and eco.happiness < 50.0, "parco"],
	]
	for pr in priorities:
		if pr[0]:
			if _grow(pr[1]):
				return true
			if pr[1] == "parco":
				continue  # il parco è utile ma non vale la pena aspettarlo
			if not (eco.materials_rate == 0.0 and eco.materials < eco.next_build_cost(pr[1]).y):
				return false
	# 3) altrimenti l'acquisto più economico tra negozi e segherie
	var best_type := ""
	var best_cost := INF
	for type in ["negozio", "segheria"]:
		if not eco.is_unlocked(type):
			continue
		var c := _cheapest_option(type)
		if c.x < best_cost:
			best_cost = c.x
			best_type = type
	if best_type == "":
		return false
	return _grow(best_type)


func _unpowered() -> int:
	var n := 0
	for p in eco.powered:
		if not eco.powered[p]:
			n += 1
	return n


func _cheapest_option(type: String) -> Vector2:
	# costo del modo più economico di far crescere quel tipo (costruire o potenziare)
	var best := Vector2(INF, INF)
	if _free_cells().size() > 0 or _next_road() != Vector2i(-1, -1):
		best = eco.next_build_cost(type)
	var bi := _cheapest_branch(type)
	if bi >= 0 and eco.branch_cost(type, bi).x < best.x:
		best = eco.branch_cost(type, bi)
	return best


func _cheapest_branch(type: String) -> int:
	# ramo non completo con il prossimo grado più economico (-1 se non ce ne sono)
	if not eco.has_branches(type) or eco.count_of(type) == 0:
		return -1
	var best := -1
	for i in B.BRANCHES[type].size():
		if eco.branch_grade(type, i) >= B.BRANCH_GRADES:
			continue
		if best == -1 or eco.branch_cost(type, i).x < eco.branch_cost(type, best).x:
			best = i
	return best


func _grow(type: String) -> bool:
	var free_cells := _free_cells()
	if free_cells.is_empty():
		# niente lotti collegati liberi: prima un pezzo di strada
		var r := _next_road()
		if r != Vector2i(-1, -1) and eco.can_afford(eco.next_build_cost("strada")):
			return eco.build("strada", r) == ""
	var build_c := eco.next_build_cost(type) if free_cells.size() > 0 else Vector2(INF, INF)
	var bi := _cheapest_branch(type)
	var up_c := eco.branch_cost(type, bi) if bi >= 0 else Vector2(INF, INF)
	if build_c.x <= up_c.x:
		if eco.can_afford(build_c):
			return eco.build(type, _pick_cell(type, free_cells)) == ""
	elif eco.can_afford(up_c):
		return eco.buy_branch(type, bi) == ""
	return false


func _next_road() -> Vector2i:
	# primo lotto di strada del piano che si attacca a una strada già collegata
	for x in B.GRID_SIZE:
		for y in B.GRID_SIZE:
			var p := Vector2i(x, y)
			if _is_road_plan(p) and eco.cell_unlocked(p) and not eco.buildings.has(p) and eco._touches_connected_road(p):
				return p
	return Vector2i(-1, -1)


func _free_cells() -> Array:
	# lotti liberi, fuori dal piano strade, che toccano una strada collegata
	var out := []
	for x in B.GRID_SIZE:
		for y in B.GRID_SIZE:
			var p := Vector2i(x, y)
			if eco.cell_unlocked(p) and not eco.buildings.has(p) and not _is_road_plan(p) and eco._touches_connected_road(p):
				out.append(p)
	return out


func _pick_cell(type: String, cells: Array) -> Vector2i:
	# industrie e centrali lontano dall'ingresso, il resto vicino
	var best: Vector2i = cells[0]
	var industrial := type == "segheria" or type == "centrale"
	for p in cells:
		var score: int = p.x + p.y
		var best_score: int = best.x + best.y
		if (industrial and score > best_score) or (not industrial and score < best_score):
			best = p
	return best
