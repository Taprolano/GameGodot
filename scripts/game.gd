extends Node
## Autoload "Game": tiene lo stato della partita, fa scorrere il tempo,
## salva, calcola la produzione offline, fa comparire gli eventi dei minigiochi in città
## e il prestige (dati "meta" che restano tra una città e l'altra).

signal city_changed          # edifici o quartieri cambiati: ridisegnare la città
signal notify(text: String)  # messaggio breve da mostrare a schermo
signal event_changed         # un evento minigioco è comparso o sparito

const Economy = preload("res://scripts/economy.gd")
const B = preload("res://scripts/balance.gd")
const Objectives = preload("res://scripts/objectives.gd")
const SAVE_PATH := "user://save.json"
const LOG_PATH := "user://curva.csv"

var eco: Economy = Economy.new()
var speed := 1.0              # velocità del tempo (pannello debug)
# Evento minigioco in città: {"id": minigioco, "pos": Vector2i, "left": secondi} oppure vuoto
var event := {}
var event_wait := B.EVENT_WAIT_MIN   # secondi al prossimo evento
var minigame_records := {}    # minigioco -> miglior risultato (0-1)
var minigames_unlocked := []  # minigiochi sbloccati (restano dopo il prestige)
var minigame_active := false
var pending_message := ""  # messaggio di bentornato

# --- Meta: resta dopo il prestige ---
var prestige_points := 0       # punti da spendere nell'albero
var prestige_levels := {}      # nodo dell'albero -> livello comprato
var city_number := 1           # quante città hai fondato (1 = la prima)
var region := "pianura"
var tutorial_step := 0        # passo del tutorial (oltre l'ultimo = finito o saltato)

var obj: Objectives = Objectives.new()   # obiettivi e traguardi

var _objective_timer := 0.0
var _autosave_timer := 0.0
var _log_timer := 0.0


func _ready() -> void:
	apply_mods()
	load_game()


func _process(delta: float) -> void:
	var dt := delta * speed
	eco.tick(dt)
	_check_minigame_unlocks()
	_update_event(dt)
	_objective_timer += delta
	if _objective_timer >= 1.0:
		_objective_timer = 0.0
		var had := obj.achievements.size()
		for msg in obj.update(self):
			notify.emit(msg)
		if obj.achievements.size() != had:
			apply_mods()
	_autosave_timer += delta
	if _autosave_timer >= 10.0:
		_autosave_timer = 0.0
		save_game()
	_log_timer += dt
	if _log_timer >= 60.0:
		_log_timer = 0.0
		_write_log_line()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game()


# ---------------------------------------------------------------- azioni (chiamate dall'interfaccia)
func build(type: String, pos: Vector2i) -> bool:
	var ok_text: String = "" if type == "strada" else tr("Costruito: ") + tr(B.BUILDINGS[type]["name"])
	return _result(eco.build(type, pos), ok_text)


func upgrade(pos: Vector2i) -> bool:
	return _result(eco.upgrade(pos), "")


func buy_branch(type: String, i: int) -> bool:
	var ok := _result(eco.buy_branch(type, i), "")
	if ok and eco.branch_grade(type, i) >= B.BRANCH_GRADES:
		notify.emit(tr("Ramo completo: %s - %s") % [tr(B.BUILDINGS[type]["name"]), tr(B.BRANCHES[type][i]["name"])])
	return ok


func move(from: Vector2i, to: Vector2i) -> bool:
	return _result(eco.move(from, to), "")


func remove_road(pos: Vector2i) -> bool:
	return _result(eco.remove_road(pos), "")


func remove_at(pos: Vector2i) -> bool:
	return _result(eco.remove_at(pos), "")


func buy_spec(id: String) -> bool:
	return _result(eco.spec_buy(id), tr("Specializzazione: %s") % tr(B.SPEC_NODES[id]["name"]) if B.SPEC_NODES.has(id) else "")


func buy_district(d: Vector2i) -> bool:
	return _result(eco.buy_district(d), tr("Nuovo quartiere comprato"))


func _result(err: String, ok_text: String) -> bool:
	if err != "":
		notify.emit(err)
		return false
	if ok_text != "":
		notify.emit(ok_text)
	city_changed.emit()
	return true


# ---------------------------------------------------------------- minigiochi
func minigame_unlocked(id: String = "") -> bool:
	if id == "":
		return not minigames_unlocked.is_empty()
	return minigames_unlocked.has(id)


func _check_minigame_unlocks() -> void:
	# si sbloccano in ordine, quando le monete guadagnate superano la soglia
	for id in B.MINIGAME_ORDER:
		if not minigames_unlocked.has(id) and city_number >= B.MINIGAMES[id].get("city", 1) and eco.coins_total >= B.MINIGAMES[id]["unlock"]:
			minigames_unlocked.append(id)
			notify.emit(tr("Nuovo minigioco: ") + tr(B.MINIGAMES[id]["name"]))


func next_minigame_unlock() -> String:
	for id in B.MINIGAME_ORDER:
		if not minigames_unlocked.has(id):
			return id
	return ""


# ---------------------------------------------------------------- eventi in città
func _new_wait() -> float:
	var w := randf_range(B.EVENT_WAIT_MIN, B.EVENT_WAIT_MAX)
	return w * maxf(0.1, 1.0 - tree_value("eventi") / 100.0)


func _update_event(dt: float) -> void:
	if minigame_active or not minigame_unlocked():
		return
	if not Settings.show_events:
		# fumetti spenti nelle opzioni: niente eventi (quello in corso sparisce)
		if not event.is_empty():
			event = {}
			event_wait = _new_wait()
			event_changed.emit()
		return
	if event.is_empty():
		event_wait -= dt
		if event_wait <= 0.0:
			_spawn_event()
		return
	event["left"] -= dt
	if event["left"] <= 0.0:
		event = {}
		event_wait = _new_wait()
		event_changed.emit()
		notify.emit(tr("L'evento in città è finito"))
	elif not event_spot_ok(event["id"], event["pos"]):
		# l'edificio è stato spostato o tolto: l'evento sparisce senza costi
		event = {}
		event_wait = B.EVENT_RETRY
		event_changed.emit()


## Posti della città dove può comparire il fumetto di un minigioco (primo tipo presente)
func event_spots(id: String) -> Array:
	for t in B.MINIGAME_SPOTS.get(id, []):
		var found: Array = []
		for p in eco.buildings:
			if event_spot_ok(id, p, t):
				found.append(p)
		if not found.is_empty():
			return found
	return []


func event_spot_ok(id: String, p: Vector2i, only_type := "") -> bool:
	if not eco.buildings.has(p):
		return false
	var t: String = eco.buildings[p]["type"]
	for want in B.MINIGAME_SPOTS.get(id, []):
		if only_type != "" and want != only_type:
			continue
		if want == "incrocio":
			if t == "strada" and _road_exits(p) >= 3:
				return true
		elif want == t:
			return true
	return false


func _road_exits(p: Vector2i) -> int:
	var n := 0
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if eco.type_at(p + d) == "strada":
			n += 1
	return n


func _spawn_event() -> void:
	var choices: Array = []
	for id in minigames_unlocked:
		var spots := event_spots(id)
		if not spots.is_empty():
			choices.append([id, spots])
	if choices.is_empty():
		event_wait = B.EVENT_RETRY
		return
	var c: Array = choices.pick_random()
	event = {"id": c[0], "pos": c[1].pick_random(), "left": B.EVENT_DURATION}
	event_changed.emit()
	notify.emit(tr("Qualcosa succede in città: %s! Clicca il fumetto") % tr(B.MINIGAMES[c[0]]["name"]))


## Clic sul fumetto: toglie l'evento e restituisce il minigioco da aprire ("" se non c'è)
func start_event() -> String:
	if event.is_empty() or minigame_active:
		return ""
	var id: String = event["id"]
	event = {}
	event_wait = _new_wait()
	minigame_active = true
	event_changed.emit()
	return id


## Solo per il pannello debug: fa comparire subito un evento
func debug_event_now() -> void:
	if not event.is_empty():
		event = {}
	event_wait = 0.0
	_spawn_event()


func _record(id: String, result: float) -> String:
	var old: float = minigame_records.get(id, 0.0)
	if result > old:
		minigame_records[id] = result
		return tr("\nNuovo record!")
	return ""


func finish_minigame(id: String, result: float, line: String) -> String:
	# premio = minuti della produzione attuale (monete e materiali) * risultato
	minigame_active = false
	obj.minigames_played += 1
	var minutes := result * B.MINIGAME_MAX_MINUTES * (1.0 + tree_value("minigiochi") / 100.0 + eco.spec_value("minigame"))
	var c := eco.coins_rate * 60.0 * minutes
	var m := eco.materials_rate * 60.0 * minutes
	eco.add_coins(c)
	eco.materials += m
	var record := _record(id, result)
	save_game()
	return tr("%s\nRisultato: %d%%\nPremio: %.1f minuti di produzione\n+%s monete  +%s materiali%s") % [
		line, roundi(result * 100), minutes, fmt(c), fmt(m), record]


# ---------------------------------------------------------------- salvataggio e offline
func save_game() -> void:
	var data := eco.to_dict()
	data["event"] = {} if event.is_empty() else {"id": event["id"], "x": event["pos"].x, "y": event["pos"].y, "left": event["left"]}
	data["event_wait"] = event_wait
	data["meta"] = {
		"prestige_points": prestige_points, "prestige_levels": prestige_levels,
		"city_number": city_number, "region": region,
		"minigames_unlocked": minigames_unlocked, "minigame_records": minigame_records,
		"objectives": obj.to_dict(), "tutorial_step": tutorial_step,
	}
	data["saved_at"] = Time.get_unix_time_from_system()
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "\t"))


func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		eco.reset()
		return
	var text := FileAccess.get_file_as_string(SAVE_PATH)
	var data = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		push_warning(tr("Salvataggio illeggibile, si riparte da zero"))
		eco.reset()
		return
	var meta: Dictionary = data.get("meta", {})
	prestige_points = int(meta.get("prestige_points", 0))
	prestige_levels = {}
	var lv: Dictionary = meta.get("prestige_levels", {})
	for k in lv:
		if k == "gettoni":   # vecchio nodo dei gettoni: i livelli comprati passano agli eventi
			prestige_levels["eventi"] = mini(int(lv[k]), B.PRESTIGE_TREE["eventi"]["max"])
		elif B.PRESTIGE_TREE.has(k):
			# livelli oltre il nuovo massimo: si restituiscono i punti spesi
			var mx: int = B.PRESTIGE_TREE[k]["max"]
			for l in range(mx, int(lv[k])):
				prestige_points += B.tree_cost(k, l)
			prestige_levels[k] = mini(int(lv[k]), mx)
	city_number = int(meta.get("city_number", 1))
	region = meta.get("region", "pianura")
	if not B.REGIONS.has(region):
		region = "pianura"
	tutorial_step = 0
	minigames_unlocked = []
	for id in meta.get("minigames_unlocked", []):
		if B.MINIGAMES.has(id):
			minigames_unlocked.append(id)
	minigame_records = {}
	var rec: Dictionary = meta.get("minigame_records", {})
	for id in rec:
		if B.MINIGAMES.has(id):
			minigame_records[id] = float(rec[id])
	obj.from_dict(meta.get("objectives", {}))
	tutorial_step = int(meta.get("tutorial_step", 0))
	apply_mods()
	if not eco.from_dict(data):
		pending_message = tr("Il salvataggio era di una versione vecchia del prototipo: si riparte da zero")
		return
	var refund_msg := ""
	if eco.legacy_refund.x > 0.0 or eco.legacy_refund.y > 0.0:
		refund_msg = tr("I livelli degli edifici sono stati sostituiti dai rami di potenziamento: ti sono stati restituiti %s monete e %s materiali") % [fmt(eco.legacy_refund.x), fmt(eco.legacy_refund.y)]
		eco.legacy_refund = Vector2.ZERO
	event = {}
	var ev = data.get("event", {})
	if typeof(ev) == TYPE_DICTIONARY and B.MINIGAMES.has(ev.get("id", "")):
		event = {"id": ev["id"], "pos": Vector2i(int(ev.get("x", 0)), int(ev.get("y", 0))), "left": float(ev.get("left", 0.0))}
	event_wait = float(data.get("event_wait", B.EVENT_WAIT_MIN))
	# produzione offline, con un limite di ore
	var away: float = Time.get_unix_time_from_system() - float(data.get("saved_at", 0.0))
	away = clampf(away, 0.0, (B.OFFLINE_MAX_HOURS + tree_value("offline")) * 3600.0)
	if away > 5.0:
		var before_c := eco.coins
		var before_m := eco.materials
		eco.tick(away * B.OFFLINE_EFFICIENCY)
		# l'evento in corso scade anche mentre il gioco è chiuso; l'attesa del prossimo scorre
		if not event.is_empty():
			event["left"] -= away
			if event["left"] <= 0.0:
				event = {}
		event_wait = maxf(0.0, event_wait - away)
		var msg := tr("Bentornato! In %s la città ha prodotto %s monete e %s materiali (a gioco chiuso si produce al %d%%, per al massimo %s)") % [
			fmt_time(away), fmt(eco.coins - before_c), fmt(eco.materials - before_m), roundi(B.OFFLINE_EFFICIENCY * 100),
			fmt_time((B.OFFLINE_MAX_HOURS + tree_value("offline")) * 3600.0)]
		# lo mostra l'interfaccia appena è pronta
		pending_message = msg
	if refund_msg != "":
		pending_message = refund_msg if pending_message == "" else pending_message + "\n" + refund_msg


func reset_game() -> void:
	# azzera tutto, anche il prestige (pannello debug)
	prestige_points = 0
	prestige_levels = {}
	city_number = 1
	region = "pianura"
	minigames_unlocked = []
	minigame_records = {}
	obj = Objectives.new()
	apply_mods()
	eco.reset()
	event = {}
	event_wait = B.EVENT_WAIT_MIN
	if FileAccess.file_exists(LOG_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(LOG_PATH))
	save_game()
	city_changed.emit()
	notify.emit(tr("Partita azzerata"))


# ---------------------------------------------------------------- prestige
func tree_level(node: String) -> int:
	return prestige_levels.get(node, 0)


func tree_value(node: String) -> float:
	return B.PRESTIGE_TREE[node]["value"] * tree_level(node)


func apply_mods() -> void:
	# traduce albero e regione nei modificatori dell'economia
	var r: Dictionary = B.REGIONS[region]
	eco.mods = {
		"prod": (1.0 + tree_value("produzione") / 100.0) * obj.achievement_mult(),
		"cost": maxf(0.1, 1.0 - tree_value("costi") / 100.0),
		"materials": r["materials"] * (1.0 + tree_value("materiali") / 100.0),
		"shop": r["shop"],
		"happiness": r["happiness"],
		"entrance_energy": tree_value("energia"),
		"start_coins": tree_value("partenza"),
		"blocked": r["blocked"],
		"no_competition": r.get("no_competition", false),
		"cluster_mult": r.get("cluster_mult", 1.0),
		"group_size": r.get("group_size", B.GROUP_SIZE),
	}
	eco.recompute()


func prestige_available() -> bool:
	return eco.prestige_ready()


## La regione si può scegliere per la prossima città?
func region_open(r: String) -> bool:
	return city_number + 1 >= B.REGIONS[r].get("city", 1)


## Il bonus permanente si può comprare in questa città?
func tree_open(node: String) -> bool:
	return city_number >= B.PRESTIGE_TREE[node].get("city", 1)


func prestige_gain() -> int:
	return B.prestige_gain(eco.coins_total)


func do_prestige(new_region: String) -> bool:
	if not prestige_available() or not B.REGIONS.has(new_region) or not region_open(new_region):
		return false
	var gain := prestige_gain()
	prestige_points += gain
	city_number += 1
	region = new_region
	obj.reset_active()
	apply_mods()
	eco.reset()
	event = {}
	event_wait = B.EVENT_WAIT_MIN
	save_game()
	city_changed.emit()
	notify.emit(tr("Fondata la città n. %d in %s: +%d punti prestigio") % [city_number, tr(B.REGIONS[region]["name"]), gain])
	return true


func buy_tree(node: String) -> bool:
	var lvl := tree_level(node)
	if not tree_open(node):
		notify.emit(tr("Si sblocca dalla città n. %d") % B.PRESTIGE_TREE[node]["city"])
		return false
	if lvl >= B.PRESTIGE_TREE[node]["max"]:
		notify.emit(tr("Livello massimo"))
		return false
	var c := B.tree_cost(node, lvl)
	if prestige_points < c:
		notify.emit(tr("Servono %d punti prestigio") % c)
		return false
	prestige_points -= c
	prestige_levels[node] = lvl + 1
	apply_mods()
	save_game()
	city_changed.emit()
	return true


# ---------------------------------------------------------------- registro per le curve
# Ogni 60 secondi di gioco aggiunge una riga a curva.csv (apribile con Excel).
func _write_log_line() -> void:
	var new_file := not FileAccess.file_exists(LOG_PATH)
	var f: FileAccess
	if new_file:
		f = FileAccess.open(LOG_PATH, FileAccess.WRITE)
		if f:
			f.store_line("minuti;monete;monete_totali;monete_al_sec;materiali;materiali_al_sec;abitanti;felicita;energia_prod;energia_uso;edifici")
	else:
		f = FileAccess.open(LOG_PATH, FileAccess.READ_WRITE)
		if f:
			f.seek_end()
	if f == null:
		return
	f.store_line("%.1f;%.0f;%.0f;%.2f;%.0f;%.2f;%.0f;%.0f;%.0f;%.0f;%d" % [
		eco.play_time / 60.0, eco.coins, eco.coins_total, eco.coins_rate,
		eco.materials, eco.materials_rate, eco.citizens, eco.happiness,
		eco.energy_prod, eco.energy_use, eco.buildings.size()])


# ---------------------------------------------------------------- formattazione numeri
static func fmt(v: float) -> String:
	var a := absf(v)
	if a < 1000.0:
		return str(floori(v))
	if Settings.number_format == 1:
		# scientifico: 1.25e6
		var e := floori(log(a) / log(10.0))
		var m := v / pow(10.0, e)
		if absf(m) >= 9.995:   # l'arrotondamento a 2 cifre porterebbe a 10.00
			m /= 10.0
			e += 1
		return "%.2fe%d" % [m, e]
	var units := ["K", "M", "B", "T", "Qa", "Qi"]
	var i := -1
	while a >= 1000.0 and i < units.size() - 1:
		a /= 1000.0
		v /= 1000.0
		i += 1
	return "%.2f%s" % [v, units[i]]


## Giorni passati in città (con la parte del giorno), dalla mezzanotte del primo giorno
func day_float() -> float:
	return eco.play_time / B.DAY_SECONDS + B.DAY_START


## Ora del giorno da 0 a 1 (0 = mezzanotte, 0.5 = mezzogiorno)
func time_of_day() -> float:
	return fposmod(day_float(), 1.0)


const MONTHS := ["gen", "feb", "mar", "apr", "mag", "giu", "lug", "ago", "set", "ott", "nov", "dic"]


## Data e ora in città, es. "12 mar 2000  14:30" (l'ora va a scatti di 10 minuti)
func date_text() -> String:
	var d := Time.get_datetime_dict_from_unix_time(B.START_UNIX + int(floor(day_float())) * 86400)
	var minutes := int(time_of_day() * 1440.0) / 10 * 10
	return "%d %s %d  %02d:%02d" % [d["day"], tr(MONTHS[d["month"] - 1]), d["year"], minutes / 60, minutes % 60]


func fmt_time(sec: float) -> String:
	var s := int(sec)
	if s < 60:
		return tr("%d s") % s
	if s < 3600:
		return tr("%d min") % (s / 60)
	return tr("%d h %d min") % [s / 3600, (s % 3600) / 60]
