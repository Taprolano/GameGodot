extends RefCounted
## Obiettivi a breve (3 alla volta, con premio) e traguardi permanenti.
## Gli obiettivi si generano da modelli e crescono con quanti ne hai completati.
## I traguardi restano dopo il prestige e danno un piccolo bonus alla produzione.

const B = preload("res://scripts/balance.gd")

# --- Traguardi permanenti: id -> [nome, descrizione] ---
const ACHIEVEMENTS := {
	"prima_casa": ["Si comincia", "Costruisci la prima casa"],
	"dieci_negozi": ["Via dello shopping", "Abbi 10 negozi nella stessa città"],
	"primo_viale": ["Alberi lungo la strada", "Trasforma una strada in viale"],
	"quartiere": ["Allargarsi", "Compra un nuovo quartiere"],
	"isolato": ["Tutti vicini", "Forma un isolato di 4 edifici uguali"],
	"livello_25": ["Grattacielo", "Completa un ramo di potenziamento"],
	"milione": ["Milionari", "Guadagna 1 milione di monete in una città"],
	"prestige": ["Nuova vita", "Fonda la seconda città"],
	"minigiochi": ["Giocatore della fiera", "Sblocca tutti i minigiochi"],
	"perfetto": ["Perfezionista", "Fai il 100% in un minigioco"],
	"felici": ["Città felice", "Felicità media almeno 75 con 10 case"],
	"obiettivi_20": ["Sempre impegnati", "Completa 20 obiettivi"],
}

# Obiettivi attivi: {"kind", "target", "start", "text", "reward": "min"}  (premio: minuti di produzione)
var active: Array = []
var completed := 0
var achievements := {}   # id -> true
var minigames_played := 0
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.randomize()


# ---------------------------------------------------------------- obiettivi
func _new_objective(game) -> Dictionary:
	var e = game.eco
	var step := 1 + completed / 3    # diventano più grandi man mano
	var kinds: Array = ["build", "build", "grades", "rate", "earn", "minigame"]
	if e.is_unlocked("segheria"):
		kinds.append("materials")
	if e.count_of("strada") > 3:
		kinds.append("viale")
	var kind: String = kinds[_rng.randi_range(0, kinds.size() - 1)]
	# evita due obiettivi uguali insieme
	for o in active:
		if o["kind"] == kind and kind != "build":
			kind = "build"
	var o := {"kind": kind, "reward": "min"}
	match kind:
		"build":
			var types: Array = []
			for t in ["casa", "negozio", "segheria", "centrale", "parco"]:
				if e.is_unlocked(t):
					types.append(t)
			var t: String = types[_rng.randi_range(0, types.size() - 1)]
			var n := mini(2 + step, 10) if t in ["casa", "negozio"] else 1
			o["type"] = t
			o["start"] = e.count_of(t)
			o["target"] = o["start"] + n
		"grades":
			o["start"] = _grades(e)
			o["target"] = o["start"] + mini(step, 5)
		"rate":
			var r := maxf(10.0, e.coins_rate * 2.0)
			o["target"] = r
		"earn":
			var amount := maxf(500.0, e.coins_rate * 300.0)
			o["start"] = e.coins_total
			o["target"] = e.coins_total + amount
		"materials":
			var amount := maxf(50.0, e.materials_rate * 300.0)
			o["target"] = e.materials + amount
		"minigame":
			o["start"] = minigames_played
			o["target"] = minigames_played + 1
		"viale":
			pass
	o["text"] = ""   # il testo si scrive al momento (nella lingua scelta): text_of()
	return o


func _progress(game, o: Dictionary) -> float:
	var e = game.eco
	match o["kind"]:
		"build":
			return float(e.count_of(o["type"]) - o["start"]) / (o["target"] - o["start"])
		"grades":
			return float(_grades(e) - o["start"]) / (o["target"] - o["start"])
		"rate":
			return e.coins_rate / o["target"]
		"earn":
			return (e.coins_total - o["start"]) / (o["target"] - o["start"])
		"materials":
			return e.materials / o["target"]
		"minigame":
			return float(minigames_played - o["start"]) / (o["target"] - o["start"])
		"viale":
			for p in e.buildings:
				if e.buildings[p]["type"] == "strada" and e.buildings[p]["level"] >= 2:
					return 1.0
			return 0.0
	return 0.0


func progress_of(game, i: int) -> float:
	return clampf(_progress(game, active[i]), 0.0, 1.0)


## Da chiamare spesso (una volta al secondo basta). Restituisce i testi da mostrare.
func update(game) -> Array:
	var messages: Array = []
	while active.size() < B.OBJECTIVES_ACTIVE:
		active.append(_new_objective(game))
	for i in active.size():
		var o: Dictionary = active[i]
		if _progress(game, o) >= 1.0:
			completed += 1
			var c: float = game.eco.coins_rate * 60.0 * B.OBJECTIVE_REWARD_MINUTES
			game.eco.add_coins(c)
			messages.append(tr("Obiettivo completato! +%s monete") % game.fmt(c))
			active[i] = _new_objective(game)
	messages.append_array(_check_achievements(game))
	return messages


## Dopo il prestige gli obiettivi ripartono (i traguardi restano)
func reset_active() -> void:
	active = []


# ---------------------------------------------------------------- traguardi
func _check_achievements(game) -> Array:
	var e = game.eco
	var got: Array = []
	var checks := {
		"prima_casa": e.count_of("casa") >= 1,
		"dieci_negozi": e.count_of("negozio") >= 10,
		"primo_viale": _progress(game, {"kind": "viale"}) >= 1.0,
		"quartiere": e.districts.size() >= 2,
		"isolato": _max_group(e) >= B.GROUP_SIZE,
		"livello_25": _any_branch_complete(e),
		"milione": e.coins_total >= 1000000.0,
		"prestige": game.city_number >= 2,
		"minigiochi": game.minigames_unlocked.size() >= B.MINIGAME_ORDER.size(),
		"perfetto": _has_perfect(game),
		"felici": e.house_happiness.size() >= 10 and e.happiness >= 75.0,
		"obiettivi_20": completed >= 20,
	}
	for id in checks:
		if checks[id] and not achievements.has(id):
			achievements[id] = true
			got.append(tr("Traguardo: %s (+%d%% produzione per sempre)") % [tr(ACHIEVEMENTS[id][0]), roundi(B.ACHIEVEMENT_BONUS * 100)])
	return got


## Gradi di potenziamento comprati in tutta la città
static func _grades(e) -> int:
	var n := 0
	for t in e.branches:
		n += e.branch_total(t)
	return n


static func _any_branch_complete(e) -> bool:
	for t in e.branches:
		if not e.branches_completed(t).is_empty():
			return true
	return false


static func _max_group(e) -> int:
	var m := 0
	for p in e.group_size:
		m = maxi(m, e.group_size[p])
	return m


static func _has_perfect(game) -> bool:
	for id in game.minigame_records:
		if game.minigame_records[id] >= 1.0:
			return true
	return false


func achievement_mult() -> float:
	return 1.0 + B.ACHIEVEMENT_BONUS * achievements.size()


## Testo dell'obiettivo nella lingua attuale
func text_of(o: Dictionary, game) -> String:
	var t := ""
	match o["kind"]:
		"build":
			var n: int = int(o["target"]) - int(o["start"])
			var name: String = tr(B.BUILDINGS[o["type"]]["name"])
			t = tr("Costruisci un edificio: %s") % name if n == 1 else tr("Costruisci %d edifici: %s") % [n, name]
		"grades":
			var n: int = int(o["target"]) - int(o["start"])
			t = tr("Compra un grado di potenziamento") if n == 1 else tr("Compra %d gradi di potenziamento") % n
		"rate":
			t = tr("Arriva a %s monete al secondo") % game.fmt(o["target"])
		"earn":
			t = tr("Guadagna %s monete") % game.fmt(float(o["target"]) - float(o["start"]))
		"materials":
			t = tr("Accumula %s materiali") % game.fmt(o["target"])
		"minigame":
			t = tr("Gioca un minigioco")
		"viale":
			t = tr("Trasforma una strada in viale")
	var prize: String = tr("le monete di %d minuti di produzione") % int(B.OBJECTIVE_REWARD_MINUTES)
	return t + tr("  (premio: %s)") % prize


# ---------------------------------------------------------------- salvataggio
func to_dict() -> Dictionary:
	return {"active": active, "completed": completed, "achievements": achievements.keys(), "minigames_played": minigames_played}


func from_dict(d: Dictionary) -> void:
	active = []
	for o in d.get("active", []):
		if typeof(o) == TYPE_DICTIONARY and o.has("kind") and o.has("text") and o["kind"] != "level":
			active.append(o)
	completed = int(d.get("completed", 0))
	minigames_played = int(d.get("minigames_played", 0))
	achievements = {}
	for id in d.get("achievements", []):
		if ACHIEVEMENTS.has(id):
			achievements[id] = true
