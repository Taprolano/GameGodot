extends SceneTree
## Test di bilanciamento, meta e longevità.
## Fa giocare diversi tipi di giocatore (profili) con le stesse regole del gioco
## (scripts/economy.gd + i numeri di scripts/balance.gd) e stampa un rapporto:
##   - ritmo: quando arrivano le novità e quanto durano i "buchi" senza novità
##   - longevità: durata di ogni città, punti prestigio, crescita da una città all'altra
##   - meta: quali scelte rendono di più (specializzazioni, regioni, minigiochi, offline)
##   - convenienza: quanto ci mette ogni acquisto a ripagarsi (monete) in un momento della partita
##
## Uso (da terminale, nella cartella del progetto):
##   godot --headless --path . --script res://tools/balance_test.gd
## Solo alcuni profili:  ... --script res://tools/balance_test.gd -- normale casual
## Il risultato finisce anche in user://bilanciamento.csv (una riga per città di ogni profilo).
##
## Limiti (il gioco vero non è simulato in tutto):
##   - la strategia è a regole fisse, non è un giocatore vero;
##   - i minigiochi sono un premio medio (punteggio fisso), la Lotteria è trattata come gli altri;
##   - gli obiettivi (3 minuti di produzione ciascuno) non sono simulati;
##   - dei traguardi conta solo quelli che il simulatore può raggiungere.

const Economy = preload("res://scripts/economy.gd")
const B = preload("res://scripts/balance.gd")

# ---------------------------------------------------------------- profili
# act      : ogni quanti secondi il giocatore guarda la città e compra
# buys     : acquisti massimi per volta
# mg_play  : probabilità di cliccare il fumetto di un evento (0 = mai)
# mg_score : risultato medio nel minigioco (0-1)
# specs    : alberi di specializzazione scelti (vuoto = non li usa)
# regions  : regioni scelte alle città successive (in ordine, poi ricomincia)
# tree     : "prod" = punti prestigio prima in produzione; "misto" = anche offline/eventi/minigiochi
# sessions : [minuti di gioco, ore chiuso] per chi gioca a sessioni; [] = gioco continuo
# hours    : ore di GIOCO (non di calendario) da simulare
# viali    : trasforma in viale le strade accanto ai negozi
const PROFILES := {
	"ottimizzatore": {"desc": "compra ogni secondo, niente minigiochi, niente specializzazioni (come tools/simulate.gd)",
		"act": 1.0, "buys": 5, "mg_play": 0.0, "mg_score": 0.0, "specs": [], "regions": ["pianura"],
		"tree": "prod", "sessions": [], "hours": 12.0, "viali": false},
	"normale": {"desc": "guarda la città ogni 20 s, gioca 7 eventi su 10 al 60%, usa le specializzazioni, cambia regione",
		"act": 20.0, "buys": 30, "mg_play": 0.7, "mg_score": 0.6, "specs": ["turismo", "industria"],
		"regions": ["costa", "montagna", "collina", "pianura"], "tree": "misto", "sessions": [], "hours": 12.0, "viali": true},
	"minigiochi_bravo": {"desc": "come normale ma gioca tutti gli eventi al 90%",
		"act": 20.0, "buys": 30, "mg_play": 1.0, "mg_score": 0.9, "specs": ["turismo", "industria"],
		"regions": ["costa", "montagna", "collina", "pianura"], "tree": "misto", "sessions": [], "hours": 12.0, "viali": true},
	"spec_eco_tur": {"desc": "come normale, specializzazioni ecologica + turistica",
		"act": 20.0, "buys": 30, "mg_play": 0.7, "mg_score": 0.6, "specs": ["eco", "turismo"],
		"regions": ["costa", "montagna", "collina", "pianura"], "tree": "misto", "sessions": [], "hours": 12.0, "viali": true},
	"spec_eco_ind": {"desc": "come normale, specializzazioni ecologica + industriale",
		"act": 20.0, "buys": 30, "mg_play": 0.7, "mg_score": 0.6, "specs": ["eco", "industria"],
		"regions": ["costa", "montagna", "collina", "pianura"], "tree": "misto", "sessions": [], "hours": 12.0, "viali": true},
	"casual": {"desc": "2 sessioni al giorno da 20 minuti, gioco chiuso 10 ore in mezzo (offline al massimo consentito)",
		"act": 20.0, "buys": 30, "mg_play": 0.7, "mg_score": 0.6, "specs": ["turismo", "industria"],
		"regions": ["costa", "montagna", "collina", "pianura"], "tree": "misto", "sessions": [20.0, 10.0], "hours": 12.0, "viali": true},
	"lungo": {"desc": "ottimizzatore per 40 ore di gioco: fino a dove arriva il prestige",
		"act": 1.0, "buys": 5, "mg_play": 0.0, "mg_score": 0.0, "specs": [], "regions": ["pianura"],
		"tree": "prod", "sessions": [], "hours": 40.0, "viali": false},
	"normale_lungo": {"desc": "giocatore normale per 30 ore: quando finisce l'albero prestige",
		"act": 20.0, "buys": 30, "mg_play": 0.7, "mg_score": 0.6, "specs": ["turismo", "industria"],
		"regions": ["costa", "montagna", "collina", "pianura"], "tree": "misto", "sessions": [], "hours": 30.0, "viali": true},
}
const PROFILE_ORDER := ["ottimizzatore", "normale", "minigiochi_bravo", "spec_eco_tur", "spec_eco_ind", "casual", "lungo", "normale_lungo"]

const PRESTIGE_STALL := 0.03   # rifonda quando le monete/s crescono meno del 3% in 10 minuti
const GAP_LONG := 300.0        # un "buco" più lungo di 5 minuti senza novità è segnalato

# ---------------------------------------------------------------- stato del giocatore simulato
var eco: Economy
var P: Dictionary
var rng := RandomNumberGenerator.new()
var points := 0
var tree := {}
var achievements := {}
var mg_unlocked := []
var city := 1
var region := "pianura"
var played := 0.0         # secondi di gioco (aperto)
var calendar := 0.0       # secondi di calendario (anche chiuso)
var city_start_played := 0.0
var city_start_cal := 0.0
var novelties := []       # [secondi dall'inizio città, testo]
var seen := {}
var rate_10min_ago := 0.0
var best_ratio := 0.0
var tree_done_at := -1.0
var event_wait := 0.0
var mg_income := 0.0      # monete dai minigiochi nella città
var offline_income := 0.0
var purchases := 0
var cities := []          # risultati per città
var csv: FileAccess


func _init() -> void:
	rng.seed = 12345
	var wanted: Array = []
	for a in OS.get_cmdline_user_args():
		if PROFILES.has(a):
			wanted.append(a)
	if wanted.is_empty():
		wanted = PROFILE_ORDER
	csv = FileAccess.open("user://bilanciamento.csv", FileAccess.WRITE)
	if csv:
		csv.store_line("profilo;citta;regione;ore_gioco;ore_calendario;monete_totali;monete_sec_max;punti;quartieri;edifici;rami_completi;nodi_spec;uniche;minigiochi_sbloccati;quota_minigiochi;quota_offline;buco_max_min;acquisti")
	print("Test di bilanciamento - numeri di scripts/balance.gd\n")
	_roi_report()
	for name in wanted:
		_run_profile(name)
	print("\nRisultati per città in ", ProjectSettings.globalize_path("user://bilanciamento.csv"))
	quit()


# ================================================================ profili
func _run_profile(name: String) -> void:
	P = PROFILES[name]
	eco = Economy.new()
	points = 0
	tree = {}
	achievements = {}
	mg_unlocked = []
	city = 1
	region = "pianura"
	played = 0.0
	calendar = 0.0
	cities = []
	tree_done_at = -1.0
	_apply_mods()
	_new_city_state()
	print("==================================================================")
	print("PROFILO %s: %s" % [name, P["desc"]])
	var sessions: Array = P["sessions"]
	var limit: float = P["hours"] * 3600.0
	while played < limit:
		if sessions.is_empty():
			_play(limit - played)
		else:
			_play(minf(sessions[0] * 60.0, limit - played))
			if played < limit:
				_offline(sessions[1] * 3600.0)
				_maybe_prestige_session()
	_close_city(true)
	_print_profile(name)


func _new_city_state() -> void:
	city_start_played = played
	city_start_cal = calendar
	novelties = []
	seen = {}
	rate_10min_ago = 0.0
	best_ratio = 0.0
	event_wait = rng.randf_range(B.EVENT_WAIT_MIN, B.EVENT_WAIT_MAX)
	mg_income = 0.0
	offline_income = 0.0
	purchases = 0


func _play(seconds: float) -> void:
	var end := played + seconds
	var next_act := 0.0
	var t_in := 0.0
	while played < end:
		eco.tick(1.0)
		played += 1.0
		calendar += 1.0
		t_in += 1.0
		if t_in >= next_act:
			next_act = t_in + P["act"]
			for i in P["buys"]:
				if not _act():
					break
				purchases += 1
		_events(1.0)
		_check_novelties()
		if P["sessions"].is_empty() and int(played) % 600 == 0:
			_maybe_prestige()


func _offline(seconds: float) -> void:
	var cap := (B.OFFLINE_MAX_HOURS + _tree_value("offline")) * 3600.0
	var before := eco.coins_total
	eco.tick(minf(seconds, cap) * B.OFFLINE_EFFICIENCY)
	offline_income += eco.coins_total - before
	calendar += seconds
	event_wait = maxf(0.0, event_wait - seconds)


# ---------------------------------------------------------------- minigiochi (eventi in città)
func _events(dt: float) -> void:
	for id in B.MINIGAME_ORDER:
		if not mg_unlocked.has(id) and city >= B.MINIGAMES[id].get("city", 1) and eco.coins_total >= B.MINIGAMES[id]["unlock"]:
			mg_unlocked.append(id)
			_novelty("mg_" + id, "Minigioco sbloccato: " + B.MINIGAMES[id]["name"])
	if mg_unlocked.is_empty() or P["mg_play"] <= 0.0:
		return
	event_wait -= dt
	if event_wait > 0.0:
		return
	event_wait = rng.randf_range(B.EVENT_WAIT_MIN, B.EVENT_WAIT_MAX) * maxf(0.1, 1.0 - _tree_value("eventi") / 100.0)
	if rng.randf() > P["mg_play"]:
		event_wait += B.EVENT_DURATION  # il fumetto resta finché non scade
		return
	var minutes: float = P["mg_score"] * B.MINIGAME_MAX_MINUTES * (1.0 + _tree_value("minigiochi") / 100.0 + eco.spec_value("minigame"))
	var c := eco.coins_rate * 60.0 * minutes
	eco.add_coins(c)
	eco.materials += eco.materials_rate * 60.0 * minutes
	mg_income += c


# ---------------------------------------------------------------- prestige
func _maybe_prestige() -> void:
	# rifonda quando la città smette di crescere, oppure quando i punti al minuto
	# (punti che guadagneresti / durata della città) iniziano a calare: lo fa un giocatore attento
	var stalled := rate_10min_ago > 0.0 and eco.coins_rate < rate_10min_ago * (1.0 + PRESTIGE_STALL)
	rate_10min_ago = eco.coins_rate
	if not eco.prestige_ready():
		return
	var ratio := B.prestige_gain(eco.coins_total) / maxf(60.0, played - city_start_played)
	best_ratio = maxf(best_ratio, ratio)
	if stalled or ratio < best_ratio * 0.95:
		_do_prestige()


func _maybe_prestige_session() -> void:
	# chi gioca a sessioni rifonda quando in una sessione intera non trova più niente da comprare
	var stalled := rate_10min_ago > 0.0 and eco.coins_rate < rate_10min_ago * (1.0 + PRESTIGE_STALL)
	rate_10min_ago = eco.coins_rate
	if eco.prestige_ready() and stalled:
		_do_prestige()


func _do_prestige() -> void:
	_close_city(false)
	points += B.prestige_gain(eco.coins_total)
	city += 1
	var regs: Array = []
	for r in P["regions"]:
		if city >= B.REGIONS[r].get("city", 1):
			regs.append(r)
	if regs.is_empty():
		regs = ["pianura"]
	region = regs[(city - 2) % regs.size()]
	achievements["prestige"] = true
	var order := ["produzione", "costi", "materiali"]
	if P["tree"] == "misto":
		order = ["produzione", "eventi", "minigiochi", "offline", "costi", "materiali", "energia", "partenza"]
	# spende in giro: un livello per nodo a turno, così non resta tutto in un nodo solo
	var bought := true
	while bought:
		bought = false
		for node in order:
			var lvl: int = tree.get(node, 0)
			if city >= B.PRESTIGE_TREE[node].get("city", 1) and lvl < B.PRESTIGE_TREE[node]["max"] and points >= B.tree_cost(node, lvl):
				points -= B.tree_cost(node, lvl)
				tree[node] = lvl + 1
				bought = true
				if P["tree"] == "prod":
					break
	if tree_done_at < 0.0 and B.PRESTIGE_TREE.keys().all(func(n): return tree.get(n, 0) >= B.PRESTIGE_TREE[n]["max"]):
		tree_done_at = played
	_apply_mods()
	eco.reset()
	_new_city_state()


func _tree_value(node: String) -> float:
	return B.PRESTIGE_TREE[node]["value"] * tree.get(node, 0)


func _apply_mods() -> void:
	var r: Dictionary = B.REGIONS[region]
	eco.mods = {
		"prod": (1.0 + _tree_value("produzione") / 100.0) * (1.0 + B.ACHIEVEMENT_BONUS * achievements.size()),
		"cost": maxf(0.1, 1.0 - _tree_value("costi") / 100.0),
		"materials": r["materials"] * (1.0 + _tree_value("materiali") / 100.0),
		"shop": r["shop"],
		"happiness": r["happiness"],
		"entrance_energy": _tree_value("energia"),
		"start_coins": _tree_value("partenza"),
		"blocked": r["blocked"],
		"no_competition": r.get("no_competition", false),
		"cluster_mult": r.get("cluster_mult", 1.0),
		"group_size": r.get("group_size", B.GROUP_SIZE),
	}
	eco.recompute()


# ---------------------------------------------------------------- novità e traguardi
func _novelty(key: String, text: String) -> void:
	if seen.has(key):
		return
	seen[key] = true
	novelties.append([played - city_start_played, text])


func _check_novelties() -> void:
	for type in B.BUILD_ORDER:
		if type == "strada":
			continue
		if eco.is_unlocked(type) and B.BUILDINGS[type]["unlock_total"] > 0.0:
			_novelty("unlock_" + type, "Sbloccato: " + B.BUILDINGS[type]["name"])
		if eco.count_of(type) > 0:
			_novelty("first_" + type, "Primo edificio: " + B.BUILDINGS[type]["name"])
	for d in eco.districts:
		if d != Vector2i(0, 0):
			_novelty("district_%s" % d, "Quartiere %s" % d)
	for type in eco.branches:
		for i in eco.branches_completed(type):
			_novelty("br_%s_%d" % [type, i], "Ramo completo: %s - %s" % [B.BUILDINGS[type]["name"], B.BRANCHES[type][i]["name"]])
	for id in eco.spec_nodes:
		_novelty("spec_" + id, "Specializzazione: " + B.SPEC_NODES[id]["name"])
	if eco.spec_open():
		_novelty("spec_open", "Specializzazioni aperte")
	if eco.prestige_ready():
		_novelty("prestige_open", "Prestige disponibile")
	# traguardi permanenti che il simulatore può raggiungere
	var checks := {
		"prima_casa": eco.count_of("casa") >= 1,
		"dieci_negozi": eco.count_of("negozio") >= 10,
		"quartiere": eco.districts.size() >= 2,
		"milione": eco.coins_total >= 1000000.0,
		"minigiochi": mg_unlocked.size() >= B.MINIGAME_ORDER.size(),
		"felici": eco.house_happiness.size() >= 10 and eco.happiness >= 75.0,
		"livello_25": seen.keys().any(func(k): return k.begins_with("br_")),
		"primo_viale": _has_viale(),
		"isolato": eco.group_size.values().any(func(v): return v >= B.GROUP_SIZE),
		"perfetto": P["mg_score"] >= 1.0,
	}
	for id in checks:
		if checks[id] and not achievements.has(id):
			achievements[id] = true
			_apply_mods()


func _has_viale() -> bool:
	for p in eco.buildings:
		if eco.buildings[p]["type"] == "strada" and eco.buildings[p]["level"] >= 2:
			return true
	return false


func _close_city(last: bool) -> void:
	var dur := played - city_start_played
	var cal := calendar - city_start_cal
	# buco più lungo senza novità (dall'inizio città alla fine)
	var gap := 0.0
	var prev := 0.0
	var gaps_long := 0
	for n in novelties:
		var g: float = n[0] - prev
		gap = maxf(gap, g)
		if g > GAP_LONG:
			gaps_long += 1
		prev = n[0]
	var tail := dur - prev
	var completed := 0
	for t in eco.branches:
		completed += eco.branches_completed(t).size()
	var uniques := 0
	for t in B.BUILDINGS:
		if B.BUILDINGS[t].get("unique", false) and eco.count_of(t) > 0:
			uniques += 1
	var c := {
		"city": city, "region": region, "dur": dur, "cal": cal, "total": eco.coins_total,
		"rate": eco.coins_rate, "points": B.prestige_gain(eco.coins_total) if not last else -1,
		"districts": eco.districts.size(), "buildings": eco.buildings.size(), "branches": completed,
		"spec": eco.spec_nodes.size(), "uniques": uniques, "mg": mg_unlocked.size(),
		"mg_share": mg_income / maxf(1.0, eco.coins_total), "off_share": offline_income / maxf(1.0, eco.coins_total),
		"gap": gap, "gaps_long": gaps_long, "tail": tail, "purchases": purchases,
		"novelties": novelties.duplicate(), "last": last,
	}
	cities.append(c)


func _print_profile(name: String) -> void:
	var first: Dictionary = cities[0]
	print("Città 1, momenti chiave (minuti dall'inizio):")
	var line := ""
	for n in first["novelties"]:
		line += "  %s %s\n" % [_t(n[0]), n[1]]
	print(line)
	print(" città | regione   | durata gioco | calendario | monete tot | monete/s | punti | q | rami | spec | uniche | mg | %%mg | %%off | buco max | buchi>5m | coda")
	for c in cities:
		print(" %5d | %-9s | %12s | %10s | %10s | %8s | %5s | %d | %4d | %4d | %6d | %2d | %3d | %4d | %8s | %8d | %s%s" % [
			c["city"], c["region"], _t(c["dur"]), _t(c["cal"]), _num(c["total"]), _num(c["rate"]),
			("%d" % c["points"]) if c["points"] >= 0 else "-", c["districts"], c["branches"], c["spec"], c["uniques"],
			c["mg"], roundi(c["mg_share"] * 100), roundi(c["off_share"] * 100), _t(c["gap"]), c["gaps_long"], _t(c["tail"]),
			"  (non finita)" if c["last"] else ""])
		if csv:
			csv.store_line("%s;%d;%s;%.2f;%.2f;%.0f;%.1f;%d;%d;%d;%d;%d;%d;%d;%.3f;%.3f;%.1f;%d" % [
				name, c["city"], c["region"], c["dur"] / 3600.0, c["cal"] / 3600.0, c["total"], c["rate"],
				c["points"], c["districts"], c["buildings"], c["branches"], c["spec"], c["uniques"], c["mg"],
				c["mg_share"], c["off_share"], c["gap"] / 60.0, c["purchases"]])
	print("Albero prestige alla fine: %s  (punti non spesi %d)" % [str(tree), points])
	if tree_done_at >= 0.0:
		print("Albero prestige completo dopo %s di gioco (%s di calendario)" % [_t(tree_done_at), "-" if P["sessions"].is_empty() else "vedi tabella"])
	print("Traguardi: %d di 12 -> +%d%% produzione" % [achievements.size(), roundi(achievements.size() * B.ACHIEVEMENT_BONUS * 100)])
	print("")


# ================================================================ strategia
# Base: la stessa di tools/simulate.gd, più specializzazioni, edifici unici e viali.

func _is_road_plan(p: Vector2i) -> bool:
	return p.x == 0 or posmod(p.y - B.ENTRANCE.y, 3) == 0


func _act() -> bool:
	# quartiere nuovo appena si può pagare (servono tutti per il prestige)
	for d in B.DISTRICT_COSTS:
		if eco.district_exists(d) and not eco.districts.has(d):
			if eco.materials >= eco.district_cost(d):
				return eco.buy_district(d) == ""
			if _free_cells().size() < 3 and _next_road() == Vector2i(-1, -1):
				return false  # città piena: si mettono da parte i materiali per il quartiere
			break
	# specializzazioni: nell'ordine degli alberi scelti, livello per livello
	if not P["specs"].is_empty() and eco.spec_open() and eco.spec_points_left() > 0:
		for tr_name in P["specs"]:
			for tier in 3:
				for id in B.SPEC_NODES:
					var n: Dictionary = B.SPEC_NODES[id]
					if n["tree"] == tr_name and n["tier"] == tier and eco.spec_can_buy(id) == "":
						eco.spec_buy(id)
						return true
	# edifici unici appena sbloccati
	for type in B.BUILD_ORDER:
		if B.BUILDINGS[type].get("unique", false) and eco.is_unlocked(type) and eco.count_of(type) == 0:
			var cells := _free_cells()
			if not cells.is_empty() and eco.can_afford(eco.next_build_cost(type)):
				return eco.build(type, _pick_cell(type, cells)) == ""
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
				continue
			if not (eco.materials_rate == 0.0 and eco.materials < eco.next_build_cost(pr[1]).y):
				return false
	if P["viali"]:
		var v := _viale_candidate()
		if v != Vector2i(-1, -1) and eco.can_afford(eco.upgrade_cost_at(v)) and eco.upgrade_cost_at(v).x < eco.coins_rate * 60.0:
			return eco.upgrade(v) == ""
	var best_type := ""
	var best_cost := INF
	var types := ["negozio", "segheria"]
	for t in ["casa", "centrale", "parco", "piazza", "belvedere", "porto", "campo_solare", "torre_acqua", "raffineria"]:
		# rami degli altri edifici: solo se già costruiti (il simulatore base li ignora)
		if eco.count_of(t) > 0 and not P["specs"].is_empty():
			types.append(t)
	for type in types:
		if not eco.is_unlocked(type):
			continue
		var c := _cheapest_option(type)
		if c.x < best_cost:
			best_cost = c.x
			best_type = type
	if best_type == "":
		return false
	return _grow(best_type)


func _viale_candidate() -> Vector2i:
	for p in eco.buildings:
		if eco.buildings[p]["type"] != "negozio":
			continue
		for d in Economy.N4:
			var q: Vector2i = p + d
			if eco.type_at(q) == "strada" and eco.buildings[q]["level"] < 2 and eco.connected_roads.has(q):
				return q
	return Vector2i(-1, -1)


func _unpowered() -> int:
	var n := 0
	for p in eco.powered:
		if not eco.powered[p]:
			n += 1
	return n


func _cheapest_option(type: String) -> Vector2:
	var best := Vector2(INF, INF)
	if (_free_cells().size() > 0 or _next_road() != Vector2i(-1, -1)) and not B.BUILDINGS[type].get("unique", false):
		best = eco.next_build_cost(type)
	var bi := _cheapest_branch(type)
	if bi >= 0 and eco.branch_cost(type, bi).x < best.x:
		best = eco.branch_cost(type, bi)
	return best


func _cheapest_branch(type: String) -> int:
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
		var r := _next_road()
		if r != Vector2i(-1, -1) and eco.can_afford(eco.next_build_cost("strada")):
			return eco.build("strada", r) == ""
	var build_c := eco.next_build_cost(type) if free_cells.size() > 0 and not B.BUILDINGS[type].get("unique", false) else Vector2(INF, INF)
	var bi := _cheapest_branch(type)
	var up_c := eco.branch_cost(type, bi) if bi >= 0 else Vector2(INF, INF)
	if build_c.x <= up_c.x:
		if eco.can_afford(build_c):
			return eco.build(type, _pick_cell(type, free_cells)) == ""
	elif eco.can_afford(up_c):
		return eco.buy_branch(type, bi) == ""
	return false


func _next_road() -> Vector2i:
	for x in B.GRID_SIZE:
		for y in B.GRID_SIZE:
			var p := Vector2i(x, y)
			if _is_road_plan(p) and eco.cell_unlocked(p) and not eco.buildings.has(p) and eco._touches_connected_road(p):
				return p
	return Vector2i(-1, -1)


func _free_cells() -> Array:
	var out := []
	for x in B.GRID_SIZE:
		for y in B.GRID_SIZE:
			var p := Vector2i(x, y)
			if eco.cell_unlocked(p) and not eco.buildings.has(p) and not _is_road_plan(p) and eco._touches_connected_road(p):
				out.append(p)
	return out


func _pick_cell(type: String, cells: Array) -> Vector2i:
	var best: Vector2i = cells[0]
	var industrial := type in ["segheria", "centrale", "porto", "raffineria"]
	for p in cells:
		var score: int = p.x + p.y
		var best_score: int = best.x + best.y
		if (industrial and score > best_score) or (not industrial and score < best_score):
			best = p
	return best


# ================================================================ convenienza degli acquisti
# Gioca la città 1 con il profilo "normale" fino a 30 e 70 minuti, poi prova ogni acquisto
# su una copia della città e misura quanto aumentano le monete/s.
# "Ripaga in" = costo in monete / monete al secondo in più (più basso = più conveniente).
func _roi_report() -> void:
	P = PROFILES["normale"]
	eco = Economy.new()
	tree = {}
	achievements = {}
	region = "pianura"
	_apply_mods()
	var marks := [30, 70]
	var t := 0
	for m in marks:
		while t < m * 60:
			eco.tick(1.0)
			t += 1
			if t % 20 == 0:
				for i in 30:
					if not _act():
						break
		print("Convenienza degli acquisti nella città 1 a %d minuti (monete/s %s, materiali/s %.1f):" % [m, _num(eco.coins_rate), eco.materials_rate])
		var rows := []
		var cells := _free_cells()
		for type in ["casa", "negozio", "segheria", "centrale", "parco"]:
			if not eco.is_unlocked(type) or cells.is_empty():
				continue
			var e2 := _copy()
			var cost := e2.next_build_cost(type)
			if e2.build(type, _pick_cell(type, cells)) == "":
				rows.append(["Costruisci " + B.BUILDINGS[type]["name"], cost, e2.coins_rate - eco.coins_rate, e2.materials_rate - eco.materials_rate])
		for type in ["casa", "negozio", "segheria", "centrale", "parco"]:
			if eco.count_of(type) == 0:
				continue
			for i in 3:
				if eco.branch_grade(type, i) >= B.BRANCH_GRADES:
					continue
				var e2 := _copy()
				var cost := e2.branch_cost(type, i)
				e2.coins = 1e18
				e2.materials = 1e18
				if e2.buy_branch(type, i) == "":
					rows.append(["%s: %s grado %d" % [B.BUILDINGS[type]["name"], B.BRANCHES[type][i]["name"], eco.branch_grade(type, i) + 1], cost, e2.coins_rate - eco.coins_rate, e2.materials_rate - eco.materials_rate])
		var v := _viale_candidate()
		if v != Vector2i(-1, -1):
			var e2 := _copy()
			var cost := e2.upgrade_cost_at(v)
			e2.coins = 1e18
			e2.materials = 1e18
			if e2.upgrade(v) == "":
				rows.append(["Viale accanto a un negozio", cost, e2.coins_rate - eco.coins_rate, e2.materials_rate - eco.materials_rate])
		rows.sort_custom(func(a, b): return _payback(a) < _payback(b))
		for r in rows:
			var pb := _payback(r)
			print("  %-45s costo %8s m %6s mat | monete/s %+8.1f | materiali/s %+6.2f | ripaga in %s" % [
				r[0], _num(r[1].x), _num(r[1].y), r[2], r[3], _t(pb) if pb < 1e9 else "mai (monete)"])
		print("")


func _payback(r: Array) -> float:
	return r[1].x / r[2] if r[2] > 0.001 else 1e12


func _copy() -> Economy:
	var e2 := Economy.new()
	e2.mods = eco.mods.duplicate(true)
	e2.from_dict(eco.to_dict())
	return e2


# ================================================================ utilità
static func _num(v: float) -> String:
	if v >= 1e9:
		return "%.1fB" % (v / 1e9)
	if v >= 1e6:
		return "%.1fM" % (v / 1e6)
	if v >= 1e3:
		return "%.1fK" % (v / 1e3)
	return "%.0f" % v


static func _t(sec: float) -> String:
	if sec >= 86400.0:
		return "%dg%02dh" % [int(sec) / 86400, (int(sec) % 86400) / 3600]
	return "%dh%02dm" % [int(sec) / 3600, (int(sec) % 3600) / 60]
