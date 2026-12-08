extends Node
## Autoload "Game": tiene lo stato della partita, fa scorrere il tempo,
## salva, calcola la produzione offline, gestisce i gettoni dei minigiochi
## e il prestige (dati "meta" che restano tra una città e l'altra).

signal city_changed          # edifici o quartieri cambiati: ridisegnare la città
signal notify(text: String)  # messaggio breve da mostrare a schermo

const Economy = preload("res://scripts/economy.gd")
const B = preload("res://scripts/balance.gd")
const Objectives = preload("res://scripts/objectives.gd")
const SAVE_PATH := "user://save.json"
const LOG_PATH := "user://curva.csv"

var eco: Economy = Economy.new()
var speed := 1.0              # velocità del tempo (pannello debug)
var tokens := float(B.TOKENS_MAX)
var minigame_records := {}    # minigioco -> miglior risultato (0-1)
var minigames_unlocked := []  # minigiochi sbloccati (restano dopo il prestige)
var minigame_active := false
var boost_mult := 1.0         # bonus a tempo della Lotteria
var boost_left := 0.0         # secondi di gioco rimasti del bonus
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
	if minigame_unlocked() and tokens < tokens_max():
		tokens = minf(tokens_max(), tokens + dt / B.TOKEN_RECHARGE_SEC)
	_check_minigame_unlocks()
	if boost_left > 0.0:
		boost_left -= dt
		if boost_left <= 0.0:
			boost_left = 0.0
			boost_mult = 1.0
			apply_mods()
			notify.emit(tr("Il bonus della lotteria è finito"))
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


func move(from: Vector2i, to: Vector2i) -> bool:
	return _result(eco.move(from, to), "")


func remove_road(pos: Vector2i) -> bool:
	return _result(eco.remove_road(pos), "")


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
		if not minigames_unlocked.has(id) and eco.coins_total >= B.MINIGAMES[id]["unlock"]:
			minigames_unlocked.append(id)
			notify.emit(tr("Nuovo minigioco: ") + tr(B.MINIGAMES[id]["name"]))


func next_minigame_unlock() -> String:
	for id in B.MINIGAME_ORDER:
		if not minigames_unlocked.has(id):
			return id
	return ""


func tokens_max() -> int:
	return B.TOKENS_MAX + int(tree_value("gettoni"))


func can_start_minigame(id: String) -> bool:
	return minigame_unlocked(id) and tokens >= 1.0 and not minigame_active


func start_minigame(id: String) -> bool:
	if not can_start_minigame(id):
		return false
	tokens -= 1.0
	minigame_active = true
	return true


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


func finish_minigame_boost(id: String, mult: float, minutes: float, line: String) -> String:
	# premio = produzione moltiplicata per un po' (se c'è già un bonus, tiene il più forte)
	minigame_active = false
	obj.minigames_played += 1
	minutes *= 1.0 + tree_value("minigiochi") / 100.0 + eco.spec_value("minigame")
	if mult >= boost_mult:
		boost_mult = mult
		boost_left = maxf(boost_left, minutes * 60.0)
	apply_mods()
	_record(id, mult / 3.0)
	save_game()
	return tr("%s\nProduzione x%.1f per %.0f minuti") % [line, mult, minutes]


# ---------------------------------------------------------------- salvataggio e offline
func save_game() -> void:
	var data := eco.to_dict()
	data["tokens"] = tokens
	data["boost"] = [boost_mult, boost_left]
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
		if B.PRESTIGE_TREE.has(k):
			prestige_levels[k] = int(lv[k])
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
		minigame_records[id] = float(rec[id])
	obj.from_dict(meta.get("objectives", {}))
	tutorial_step = int(meta.get("tutorial_step", 0))
	var bo: Array = data.get("boost", [1.0, 0.0])
	boost_mult = float(bo[0])
	boost_left = float(bo[1])
	apply_mods()
	if not eco.from_dict(data):
		pending_message = tr("Il salvataggio era di una versione vecchia del prototipo: si riparte da zero")
		return
	tokens = float(data.get("tokens", tokens_max()))
	# produzione offline, con un limite di ore
	var away: float = Time.get_unix_time_from_system() - float(data.get("saved_at", 0.0))
	away = clampf(away, 0.0, (B.OFFLINE_MAX_HOURS + tree_value("offline")) * 3600.0)
	if away > 5.0:
		var before_c := eco.coins
		var before_m := eco.materials
		eco.tick(away * B.OFFLINE_EFFICIENCY)
		if minigame_unlocked():
			tokens = minf(tokens_max(), tokens + away / B.TOKEN_RECHARGE_SEC)
		var msg := tr("Bentornato! In %s la città ha prodotto %s monete e %s materiali") % [
			fmt_time(away), fmt(eco.coins - before_c), fmt(eco.materials - before_m)]
		# lo mostra l'interfaccia appena è pronta
		pending_message = msg


func reset_game() -> void:
	# azzera tutto, anche il prestige (pannello debug)
	prestige_points = 0
	prestige_levels = {}
	city_number = 1
	region = "pianura"
	minigames_unlocked = []
	minigame_records = {}
	obj = Objectives.new()
	boost_mult = 1.0
	boost_left = 0.0
	apply_mods()
	eco.reset()
	tokens = float(tokens_max())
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
		"prod": (1.0 + tree_value("produzione") / 100.0) * boost_mult * obj.achievement_mult(),
		"cost": maxf(0.1, 1.0 - tree_value("costi") / 100.0),
		"materials": r["materials"] * (1.0 + tree_value("materiali") / 100.0),
		"shop": r["shop"],
		"happiness": r["happiness"],
		"entrance_energy": tree_value("energia"),
		"start_coins": tree_value("partenza"),
		"blocked": r["blocked"],
	}
	eco.recompute()


func prestige_available() -> bool:
	return eco.districts.size() >= B.PRESTIGE_UNLOCK_DISTRICTS


func prestige_gain() -> int:
	return B.prestige_gain(eco.coins_total)


func do_prestige(new_region: String) -> bool:
	if not prestige_available() or not B.REGIONS.has(new_region):
		return false
	var gain := prestige_gain()
	prestige_points += gain
	city_number += 1
	region = new_region
	obj.reset_active()
	apply_mods()
	eco.reset()
	tokens = float(tokens_max())
	save_game()
	city_changed.emit()
	notify.emit(tr("Fondata la città n. %d in %s: +%d punti prestigio") % [city_number, tr(B.REGIONS[region]["name"]), gain])
	return true


func buy_tree(node: String) -> bool:
	var lvl := tree_level(node)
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
	var units := ["K", "M", "B", "T", "Qa", "Qi"]
	var i := -1
	while a >= 1000.0 and i < units.size() - 1:
		a /= 1000.0
		v /= 1000.0
		i += 1
	return "%.2f%s" % [v, units[i]]


func fmt_time(sec: float) -> String:
	var s := int(sec)
	if s < 60:
		return tr("%d s") % s
	if s < 3600:
		return tr("%d min") % (s / 60)
	return tr("%d h %d min") % [s / 3600, (s % 3600) / 60]
