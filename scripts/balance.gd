extends RefCounted
## TUTTI I NUMERI DEL GIOCO STANNO QUI.
## Sono valori di partenza [IPOTESI], scelti solo per avere qualcosa di giocabile:
## vanno cambiati provando il prototipo. Modifica questo file e riavvia il gioco.
## Con questi valori il simulatore (tools/simulate.gd, senza minigiochi) dà circa:
##   segheria al minuto 4, centrale al minuto 7, parco al minuto 11,
##   secondo quartiere dopo circa 1 ora, terzo dopo circa 4 ore,
##   poi la crescita rallenta molto (è il punto dove andrà il prestige).
## La centrale costa solo monete: se costasse materiali, chi non ha ancora
## una segheria resterebbe bloccato (trovato con il simulatore).

# --- Mappa ---------------------------------------------------------------
const GRID_SIZE := 16          # la mappa è 16x16 lotti
const DISTRICT_SIZE := 8       # divisa in 4 quartieri da 8x8
# Costo in MATERIALI per comprare ogni quartiere (il primo è gratis).
const DISTRICT_COSTS := {
	Vector2i(0, 0): 0.0,
	Vector2i(1, 0): 1000.0,
	Vector2i(0, 1): 20000.0,
	Vector2i(1, 1): 400000.0,
}

# --- Economia di base ----------------------------------------------------
const START_COINS := 60.0
const TAX_PER_CITIZEN := 0.1   # monete al secondo per ogni abitante
const BASE_ENERGY := 10.0      # energia disponibile senza centrali
const BASE_HAPPINESS := 50.0   # felicità di una casa senza parchi né industrie vicine

# Livelli: ai livelli tondi la produzione si moltiplica.
const MILESTONES := [10, 25, 50, 100]
const MILESTONE_MULT := 2.0

# --- Produzione offline --------------------------------------------------
const OFFLINE_MAX_HOURS := 8.0
const OFFLINE_EFFICIENCY := 1.0  # 1.0 = offline si produce come online

# --- Edifici -------------------------------------------------------------
# cost_*        : costo del primo edificio di quel tipo
# build_growth  : ogni edificio dello stesso tipo costa questo fattore in più del precedente
# upgrade_*     : costo per passare dal livello 1 al 2
# upgrade_growth: ogni livello successivo costa questo fattore in più
# unlock_total  : monete guadagnate in totale (in questa partita) per sbloccarlo
# workers       : abitanti che servono come lavoratori (per livello)
# energy_use    : energia consumata (per livello)
const BUILDINGS := {
	"casa": {
		"name": "Casa", "category": "Residenziale",
		"color": Color(0.98, 0.78, 0.45), "height": 0.7,
		"cost_coins": 15.0, "cost_materials": 0.0, "build_growth": 1.18,
		"upgrade_coins": 20.0, "upgrade_materials": 0.0, "upgrade_growth": 1.17,
		"unlock_total": 0.0,
		"citizens": 5.0, "workers": 0.0, "energy_use": 0.0,
	},
	"negozio": {
		"name": "Negozio", "category": "Commerciale",
		"color": Color(0.45, 0.70, 0.98), "height": 0.9,
		"cost_coins": 40.0, "cost_materials": 0.0, "build_growth": 1.2,
		"upgrade_coins": 50.0, "upgrade_materials": 0.0, "upgrade_growth": 1.18,
		"unlock_total": 0.0,
		"coins": 1.0, "workers": 3.0, "energy_use": 1.0,
		# +25% per ogni casa nei lotti accanto (raggio 1)
		"house_bonus": 0.25, "house_bonus_radius": 1,
	},
	"segheria": {
		"name": "Segheria", "category": "Produttivo",
		"color": Color(0.70, 0.50, 0.32), "height": 1.0,
		"cost_coins": 1000.0, "cost_materials": 0.0, "build_growth": 1.25,
		"upgrade_coins": 600.0, "upgrade_materials": 10.0, "upgrade_growth": 1.2,
		"unlock_total": 5000.0,
		"materials": 0.5, "workers": 4.0, "energy_use": 3.0,
		# abbassa la felicità delle case entro 2 lotti
		"unhappiness": 15.0, "unhappiness_radius": 2,
	},
	"centrale": {
		"name": "Centrale", "category": "Energia",
		"color": Color(0.85, 0.85, 0.30), "height": 1.4,
		"cost_coins": 5000.0, "cost_materials": 0.0, "build_growth": 1.3,
		"upgrade_coins": 3000.0, "upgrade_materials": 50.0, "upgrade_growth": 1.22,
		"unlock_total": 20000.0,
		"energy": 20.0, "workers": 2.0, "energy_use": 0.0,
		"unhappiness": 8.0, "unhappiness_radius": 1,
	},
	"parco": {
		"name": "Parco", "category": "Servizi e svago",
		"color": Color(0.35, 0.80, 0.40), "height": 0.15,
		"cost_coins": 10000.0, "cost_materials": 200.0, "build_growth": 1.25,
		"upgrade_coins": 5000.0, "upgrade_materials": 100.0, "upgrade_growth": 1.2,
		"unlock_total": 60000.0,
		"happiness": 12.0, "happiness_radius": 2, "workers": 0.0, "energy_use": 0.0,
	},
}
const BUILD_ORDER := ["casa", "negozio", "segheria", "centrale", "parco"]

# --- Minigiochi ----------------------------------------------------------
const MINIGAME_UNLOCK_TOTAL := 2000.0   # monete totali per sbloccare il primo minigioco
const TOKENS_MAX := 3
const TOKEN_RECHARGE_SEC := 600.0      # un gettone ogni 10 minuti
const MINIGAME_DURATION := 30.0        # secondi di una partita
const MINIGAME_TARGET_SCORE := 25      # pacchi presi per avere il premio massimo
const MINIGAME_MAX_MINUTES := 5.0      # premio massimo = 5 minuti di produzione attuale
const MINIGAME_SPAWN_EVERY := 0.7      # secondi tra un pacco e l'altro
const MINIGAME_FALL_SPEED := 220.0     # pixel al secondo


# ===== Formule ==========================================================
# Le formule usano i numeri sopra. Cambiale qui se vuoi un'altra curva.

static func build_cost(type: String, owned: int) -> Vector2:
	# x = monete, y = materiali
	var d: Dictionary = BUILDINGS[type]
	var f := pow(d["build_growth"], owned)
	return Vector2(d["cost_coins"] * f, d["cost_materials"] * f)


static func upgrade_cost(type: String, level: int) -> Vector2:
	# costo per passare da "level" a "level + 1"
	var d: Dictionary = BUILDINGS[type]
	var f := pow(d["upgrade_growth"], level - 1)
	return Vector2(d["upgrade_coins"] * f, d["upgrade_materials"] * f)


static func level_mult(level: int) -> float:
	# produzione = base * livello * 2 per ogni traguardo raggiunto
	var m := float(level)
	for ms in MILESTONES:
		if level >= ms:
			m *= MILESTONE_MULT
	return m


static func happiness_mult(h: float) -> float:
	# felicità 0 -> x0.5, 50 -> x1.0, 100 -> x1.25 (mai zero: niente game over)
	if h < 50.0:
		return 0.5 + h / 100.0
	return 1.0 + (h - 50.0) / 200.0


static func energy_mult(produced: float, used: float) -> float:
	# senza abbastanza energia gli edifici che la usano rendono meno, minimo 25%
	if used <= produced or used <= 0.0:
		return 1.0
	return maxf(0.25, produced / used)


static func workers_mult(citizens: float, needed: float) -> float:
	# se mancano lavoratori negozi e industrie rendono in proporzione
	if needed <= 0.0 or citizens >= needed:
		return 1.0
	return citizens / needed


static func minigame_reward_minutes(score: int) -> float:
	var frac := clampf(float(score) / MINIGAME_TARGET_SCORE, 0.0, 1.0)
	return frac * MINIGAME_MAX_MINUTES
