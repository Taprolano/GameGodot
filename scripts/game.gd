extends Node
## Autoload "Game": tiene lo stato della partita, fa scorrere il tempo,
## salva, calcola la produzione offline, gestisce i gettoni dei minigiochi.

signal city_changed          # edifici o quartieri cambiati: ridisegnare la città
signal notify(text: String)  # messaggio breve da mostrare a schermo

const Economy = preload("res://scripts/economy.gd")
const B = preload("res://scripts/balance.gd")
const SAVE_PATH := "user://save.json"
const LOG_PATH := "user://curva.csv"

var eco: Economy = Economy.new()
var speed := 1.0              # velocità del tempo (pannello debug)
var tokens := float(B.TOKENS_MAX)
var minigame_best := 0
var minigame_active := false
var pending_message := ""  # messaggio di bentornato

var _autosave_timer := 0.0
var _log_timer := 0.0


func _ready() -> void:
	load_game()


func _process(delta: float) -> void:
	var dt := delta * speed
	eco.tick(dt)
	if minigame_unlocked() and tokens < B.TOKENS_MAX:
		tokens = minf(B.TOKENS_MAX, tokens + dt / B.TOKEN_RECHARGE_SEC)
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
	var ok_text: String = "" if type == "strada" else "Costruito: " + B.BUILDINGS[type]["name"]
	return _result(eco.build(type, pos), ok_text)


func upgrade(pos: Vector2i) -> bool:
	return _result(eco.upgrade(pos), "")


func move(from: Vector2i, to: Vector2i) -> bool:
	return _result(eco.move(from, to), "")


func remove_road(pos: Vector2i) -> bool:
	return _result(eco.remove_road(pos), "")


func buy_district(d: Vector2i) -> bool:
	return _result(eco.buy_district(d), "Nuovo quartiere comprato")


func _result(err: String, ok_text: String) -> bool:
	if err != "":
		notify.emit(err)
		return false
	if ok_text != "":
		notify.emit(ok_text)
	city_changed.emit()
	return true


# ---------------------------------------------------------------- minigiochi
func minigame_unlocked() -> bool:
	return eco.coins_total >= B.MINIGAME_UNLOCK_TOTAL


func can_start_minigame() -> bool:
	return minigame_unlocked() and tokens >= 1.0 and not minigame_active


func start_minigame() -> bool:
	if not can_start_minigame():
		return false
	tokens -= 1.0
	minigame_active = true
	return true


func finish_minigame(score: int) -> String:
	# premio = N minuti della produzione attuale (monete e materiali)
	minigame_active = false
	var minutes := B.minigame_reward_minutes(score)
	var c := eco.coins_rate * 60.0 * minutes
	var m := eco.materials_rate * 60.0 * minutes
	eco.add_coins(c)
	eco.materials += m
	var record := ""
	if score > minigame_best:
		minigame_best = score
		record = "\nNuovo record!"
	save_game()
	return "Pacchi presi: %d\nPremio: %.1f minuti di produzione\n+%s monete  +%s materiali%s" % [
		score, minutes, fmt(c), fmt(m), record]


# ---------------------------------------------------------------- salvataggio e offline
func save_game() -> void:
	var data := eco.to_dict()
	data["tokens"] = tokens
	data["minigame_best"] = minigame_best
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
		push_warning("Salvataggio illeggibile, si riparte da zero")
		eco.reset()
		return
	if not eco.from_dict(data):
		pending_message = "Il salvataggio era di una versione vecchia del prototipo: si riparte da zero"
		return
	tokens = float(data.get("tokens", B.TOKENS_MAX))
	minigame_best = int(data.get("minigame_best", 0))
	# produzione offline, con un limite di ore
	var away: float = Time.get_unix_time_from_system() - float(data.get("saved_at", 0.0))
	away = clampf(away, 0.0, B.OFFLINE_MAX_HOURS * 3600.0)
	if away > 5.0:
		var before_c := eco.coins
		var before_m := eco.materials
		eco.tick(away * B.OFFLINE_EFFICIENCY)
		if minigame_unlocked():
			tokens = minf(B.TOKENS_MAX, tokens + away / B.TOKEN_RECHARGE_SEC)
		var msg := "Bentornato! In %s la città ha prodotto %s monete e %s materiali" % [
			fmt_time(away), fmt(eco.coins - before_c), fmt(eco.materials - before_m)]
		# lo mostra l'interfaccia appena è pronta
		pending_message = msg


func reset_game() -> void:
	eco.reset()
	tokens = float(B.TOKENS_MAX)
	minigame_best = 0
	if FileAccess.file_exists(LOG_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(LOG_PATH))
	save_game()
	city_changed.emit()
	notify.emit("Partita azzerata")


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


static func fmt_time(sec: float) -> String:
	var s := int(sec)
	if s < 60:
		return "%d s" % s
	if s < 3600:
		return "%d min" % (s / 60)
	return "%d h %d min" % [s / 3600, (s % 3600) / 60]
