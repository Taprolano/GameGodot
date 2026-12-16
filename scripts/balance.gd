extends RefCounted
## TUTTI I NUMERI DEL GIOCO STANNO QUI.
## Sono valori di partenza [IPOTESI], scelti solo per avere qualcosa di giocabile:
## vanno cambiati provando il prototipo. Modifica questo file e riavvia il gioco.
## Per vedere l'effetto di un cambio senza giocare: tools/simulate.gd (vedi LEGGIMI.md).
## Con questi valori tools/balance_test.gd dà, 15 dicembre 2026 (giocatore "normale"):
##   città 1 circa 2 ore (prestige disponibile a 56 min), le città dopo 40-120 min;
##   albero prestige completo dopo circa 20 ore di gioco (obiettivo scelto: in linea con gli incrementali attuali);
##   minigiochi 10-35% delle monete; chi gioca a sessioni prende circa l'80% delle monete offline.

const SAVE_VERSION := 2        # cambia quando il formato del salvataggio non è più compatibile

# --- Mappa ---------------------------------------------------------------
const GRID_SIZE := 20          # la mappa è 20x20 lotti
const DISTRICT_SIZE := 10      # divisa in 4 quartieri da 10x10
# Costo in MATERIALI per comprare ogni quartiere (il primo è gratis).
const DISTRICT_COSTS := {
	Vector2i(0, 0): 0.0,
	Vector2i(1, 0): 1000.0,
	Vector2i(0, 1): 5000.0,
	Vector2i(1, 1): 20000.0,
}
# Ingresso della città: la strada che arriva da fuori. Gli edifici funzionano
# solo se toccano una strada collegata a questo lotto.
const ENTRANCE := Vector2i(0, 4)
# L'allaccio cittadino all'ingresso dà un po' di energia, come una piccola centrale.
const ENTRANCE_ENERGY := 30.0
const ENTRANCE_ENERGY_RADIUS := 5

# --- Data in gioco e ciclo giorno/notte -----------------------------------
# Un giorno in città dura DAY_SECONDS secondi di gioco; ogni città nuova parte dal
# 1 gennaio 2000 alle 7 del mattino (solo grafica: non cambia le regole).
const DAY_SECONDS := 300.0
const DAY_START := 7.0 / 24.0
const START_UNIX := 946684800   # 1 gennaio 2000, 00:00 UTC

# --- Economia di base ----------------------------------------------------
const START_COINS := 100.0
const TAX_PER_CITIZEN := 0.1   # monete al secondo per ogni abitante
const BASE_HAPPINESS := 50.0   # felicità di una casa senza parchi né industrie vicine

# Livelli: ai livelli tondi la produzione si moltiplica.
# (i vecchi livelli con raddoppio a 10/25/50/100 sono stati sostituiti dai rami di potenziamento, più in basso)

# Isolato: almeno GROUP_SIZE edifici uguali attaccati (lato con lato) rendono di più.
const GROUP_SIZE := 4
const GROUP_BONUS := 0.2       # +20%

# Strade
const VIALE_SHOP_BONUS := 0.3  # negozio che tocca un viale: +30%

# Energia: un edificio che consuma energia fuori dal raggio di ogni centrale
# (e dell'allaccio all'ingresso) rende solo questa frazione.
const UNPOWERED_MULT := 0.25

# --- Produzione offline --------------------------------------------------
const OFFLINE_MAX_HOURS := 4.0      # ore massime di produzione a gioco chiuso (l'albero "Sindaco in ferie" le alza)
const OFFLINE_EFFICIENCY := 0.25  # a gioco chiuso si produce il 25% (1.0 = come online)

# --- Edifici -------------------------------------------------------------
# cost_*        : costo del primo edificio di quel tipo
# build_growth  : ogni edificio dello stesso tipo costa questo fattore in più del precedente
# upgrade_*     : strada: costo per diventare viale. Altri edifici: costo dei vecchi livelli,
#                 serve solo per il rimborso quando si carica un salvataggio di prima dei rami
# branch_*      : costo del grado 1 di ogni ramo di potenziamento (i gradi dopo: BRANCH_COST_MULT)
# unlock_total  : monete guadagnate in totale (in questa partita) per sbloccarlo
# workers       : abitanti che servono come lavoratori
# energy_use    : energia consumata
const BUILDINGS := {
	"strada": {
		"name": "Strada", "category": "Strade",
		"color": Color(0.32, 0.32, 0.35), "height": 0.02,
		"cost_coins": 5.0, "cost_materials": 0.0, "build_growth": 1.0,
		# potenziamento = diventa viale (livello 2, massimo)
		"upgrade_coins": 150.0, "upgrade_materials": 10.0, "upgrade_growth": 1.0,
		"max_level": 2,
		"unlock_total": 0.0, "workers": 0.0, "energy_use": 0.0,
	},
	"casa": {
		"name": "Casa", "category": "Residenziale",
		"color": Color(0.98, 0.78, 0.45), "height": 0.7,
		"cost_coins": 15.0, "cost_materials": 0.0, "build_growth": 1.18,
		"upgrade_coins": 20.0, "upgrade_materials": 0.0, "upgrade_growth": 1.17,
		"branch_coins": 150.0, "branch_materials": 0.0,
		"unlock_total": 0.0,
		"citizens": 5.0, "workers": 0.0, "energy_use": 0.0,
	},
	"negozio": {
		"name": "Negozio", "category": "Commerciale",
		"color": Color(0.45, 0.70, 0.98), "height": 0.9,
		"cost_coins": 40.0, "cost_materials": 0.0, "build_growth": 1.2,
		"upgrade_coins": 50.0, "upgrade_materials": 0.0, "upgrade_growth": 1.18,
		"branch_coins": 250.0, "branch_materials": 0.0,
		"unlock_total": 0.0,
		"coins": 1.0, "workers": 3.0, "energy_use": 1.0,
		# clienti: +20% per ogni casa raggiungibile entro 4 lotti di strada
		"customer_bonus": 0.2, "customer_range": 4,
		# concorrenza: -15% per ogni altro negozio entro 2 lotti (minimo 40%)
		"competition_malus": 0.15, "competition_radius": 2, "competition_min": 0.4,
	},
	"segheria": {
		"name": "Fabbrica", "category": "Produttivo",
		"color": Color(0.70, 0.50, 0.32), "height": 1.0,
		"cost_coins": 1000.0, "cost_materials": 0.0, "build_growth": 1.25,
		"upgrade_coins": 600.0, "upgrade_materials": 10.0, "upgrade_growth": 1.2,
		"branch_coins": 800.0, "branch_materials": 10.0,
		"unlock_total": 5000.0,
		"materials": 0.5, "workers": 4.0, "energy_use": 3.0,
		# zona industriale: +15% per ogni altra fabbrica nei lotti accanto
		"cluster_bonus": 0.15,
		# abbassa la felicità delle case entro 2 lotti
		"unhappiness": 15.0, "unhappiness_radius": 2,
	},
	"centrale": {
		"name": "Centrale", "category": "Energia",
		"color": Color(0.85, 0.85, 0.30), "height": 1.4,
		# solo monete: se costasse materiali, senza segheria la partita si bloccherebbe
		"cost_coins": 5000.0, "cost_materials": 0.0, "build_growth": 1.3,
		"upgrade_coins": 3000.0, "upgrade_materials": 50.0, "upgrade_growth": 1.22,
		"branch_coins": 2000.0, "branch_materials": 50.0,
		"unlock_total": 20000.0,
		"energy": 20.0, "energy_radius": 5, "workers": 2.0, "energy_use": 0.0,
		"unhappiness": 8.0, "unhappiness_radius": 1,
	},
	"parco": {
		"name": "Parco", "category": "Servizi e svago",
		"color": Color(0.35, 0.80, 0.40), "height": 0.15,
		"cost_coins": 10000.0, "cost_materials": 200.0, "build_growth": 1.25,
		"upgrade_coins": 5000.0, "upgrade_materials": 100.0, "upgrade_growth": 1.2,
		"branch_coins": 1500.0, "branch_materials": 50.0,
		"unlock_total": 60000.0,
		"happiness": 12.0, "happiness_radius": 2, "workers": 0.0, "energy_use": 0.0,
	},
	# --- Costruzioni uniche delle specializzazioni: una sola per città, sbloccate da un nodo ---
	"campo_solare": {
		"name": "Campo solare", "category": "Energia", "spec_node": "eco_solare", "unique": true,
		"color": Color(0.25, 0.35, 0.6), "height": 0.2,
		"cost_coins": 50000.0, "cost_materials": 500.0, "build_growth": 1.0,
		"upgrade_coins": 20000.0, "upgrade_materials": 200.0, "upgrade_growth": 1.25,
		"branch_coins": 20000.0, "branch_materials": 200.0,
		"unlock_total": 0.0,
		"energy": 60.0, "energy_radius": 7, "workers": 1.0, "energy_use": 0.0,
	},
	"torre_acqua": {
		"name": "Torre dell'acqua", "category": "Servizi e svago", "spec_node": "eco_acqua", "unique": true,
		"color": Color(0.6, 0.75, 0.9), "height": 1.6,
		"cost_coins": 200000.0, "cost_materials": 2000.0, "build_growth": 1.0,
		"upgrade_coins": 50000.0, "upgrade_materials": 500.0, "upgrade_growth": 1.25,
		"branch_coins": 50000.0, "branch_materials": 500.0,
		"unlock_total": 0.0,
		"happiness": 20.0, "happiness_radius": 4, "workers": 2.0, "energy_use": 0.0,
	},
	"porto": {
		"name": "Porto container", "category": "Produttivo", "spec_node": "ind_porto", "unique": true,
		"color": Color(0.8, 0.35, 0.25), "height": 0.8,
		"cost_coins": 80000.0, "cost_materials": 0.0, "build_growth": 1.0,
		"upgrade_coins": 30000.0, "upgrade_materials": 300.0, "upgrade_growth": 1.25,
		"branch_coins": 30000.0, "branch_materials": 300.0,
		"unlock_total": 0.0,
		"materials": 5.0, "workers": 8.0, "energy_use": 5.0, "cluster_bonus": 0.0,
		"unhappiness": 10.0, "unhappiness_radius": 2,
	},
	"raffineria": {
		"name": "Raffineria", "category": "Energia", "spec_node": "ind_raffineria", "unique": true,
		"color": Color(0.55, 0.55, 0.6), "height": 1.8,
		"cost_coins": 300000.0, "cost_materials": 3000.0, "build_growth": 1.0,
		"upgrade_coins": 80000.0, "upgrade_materials": 800.0, "upgrade_growth": 1.25,
		"branch_coins": 80000.0, "branch_materials": 800.0,
		"unlock_total": 0.0,
		"energy": 150.0, "energy_radius": 8, "workers": 6.0, "energy_use": 0.0,
		"unhappiness": 25.0, "unhappiness_radius": 3,
	},
	"piazza": {
		"name": "Piazza del mercato", "category": "Turismo", "spec_node": "tur_piazza", "unique": true,
		"color": Color(0.95, 0.6, 0.4), "height": 0.3,
		"cost_coins": 60000.0, "cost_materials": 300.0, "build_growth": 1.0,
		"upgrade_coins": 25000.0, "upgrade_materials": 200.0, "upgrade_growth": 1.25,
		"branch_coins": 25000.0, "branch_materials": 200.0,
		"unlock_total": 0.0,
		"coins": 15.0, "workers": 4.0, "energy_use": 1.0,
		"customer_bonus": 0.2, "customer_range": 5,
		"competition_malus": 0.0, "competition_radius": 0, "competition_min": 1.0,
	},
	"belvedere": {
		"name": "Grattacielo panoramico", "category": "Turismo", "spec_node": "tur_belvedere", "unique": true,
		"color": Color(0.5, 0.8, 0.95), "height": 3.0,
		"cost_coins": 400000.0, "cost_materials": 4000.0, "build_growth": 1.0,
		"upgrade_coins": 100000.0, "upgrade_materials": 1000.0, "upgrade_growth": 1.25,
		"branch_coins": 100000.0, "branch_materials": 1000.0,
		"unlock_total": 0.0,
		"coins": 80.0, "workers": 10.0, "energy_use": 8.0,
		"customer_bonus": 0.3, "customer_range": 6,
		"competition_malus": 0.0, "competition_radius": 0, "competition_min": 1.0,
	},
}
# ===== Rami di potenziamento =================================================
# Ogni tipo di edificio ha 3 rami da 5 gradi. Un grado comprato vale per TUTTI gli
# edifici di quel tipo, anche quelli costruiti dopo. Si azzerano con il prestige.
# stat: cosa migliora (lo legge economy.gd); step: effetto di ogni grado.
# Quando un ramo arriva al grado 5 l'edificio cambia aspetto.
const BRANCH_GRADES := 5
const BRANCH_COST_MULT := [1.0, 3.0, 10.0, 30.0, 100.0]  # x branch_coins/branch_materials, per i gradi 1-5
const BRANCH_UPKEEP := 0.1          # +10% di lavoratori ed energia per ogni grado comprato di quel tipo
const SOLAR_HAPPINESS_RADIUS := 3   # raggio della felicità del campo solare (ramo 3)
const BRANCHES := {
	"casa": [
		{"name": "Più abitanti", "desc": "+%s%% abitanti", "stat": "citizens", "step": 0.20, "pct": true},
		{"name": "Case accoglienti", "desc": "+%s felicità in ogni casa", "stat": "own_happiness", "step": 4.0},
		{"name": "Tasse", "desc": "+%s%% tasse pagate dagli abitanti", "stat": "tax", "step": 0.15, "pct": true},
	],
	"negozio": [
		{"name": "Più monete", "desc": "+%s%% monete", "stat": "coins", "step": 0.25, "pct": true},
		{"name": "Clienti da lontano", "desc": "+%s lotti di strada in cui cerca clienti", "stat": "customer_range", "step": 1.0},
		{"name": "Meno concorrenza", "desc": "-%s%% al malus per ogni negozio vicino", "stat": "competition_less", "step": 0.03, "pct": true},
	],
	"segheria": [
		{"name": "Più materiali", "desc": "+%s%% materiali", "stat": "materials", "step": 0.25, "pct": true},
		{"name": "Zona industriale", "desc": "+%s%% in più per ogni fabbrica vicina", "stat": "cluster", "step": 0.05, "pct": true},
		{"name": "Meno rumore", "desc": "-%s infelicità alle case vicine", "stat": "unhappiness_less", "step": 3.0},
	],
	"centrale": [
		{"name": "Più energia", "desc": "+%s%% energia", "stat": "energy", "step": 0.25, "pct": true},
		{"name": "Energia in vendita", "desc": "+%s monete/s ogni 10 energia in avanzo in città", "stat": "surplus_coins", "step": 4.0},
		{"name": "Filtri", "desc": "-%s infelicità alle case vicine", "stat": "unhappiness_less", "step": 1.6},
	],
	"parco": [
		{"name": "Più verde", "desc": "+%s felicità alle case vicine", "stat": "happiness", "step": 3.0},
		{"name": "Parco più grande", "desc": "+%s lotti di raggio della felicità", "stat": "radius", "step": 1.0},
		{"name": "Visitatori", "desc": "+%s monete/s da ogni parco", "stat": "visitor_coins", "step": 2.0},
	],
	"campo_solare": [
		{"name": "Più energia", "desc": "+%s%% energia", "stat": "energy", "step": 0.25, "pct": true},
		{"name": "Rete più lunga", "desc": "+%s lotti di raggio dell'energia", "stat": "radius", "step": 1.0},
		{"name": "Energia pulita", "desc": "+%s felicità alle case entro 3 lotti", "stat": "near_happiness", "step": 2.0},
	],
	"torre_acqua": [
		{"name": "Acqua più buona", "desc": "+%s felicità alle case vicine", "stat": "happiness", "step": 4.0},
		{"name": "Rete più lunga", "desc": "+%s lotti di raggio dell'acqua", "stat": "radius", "step": 1.0},
		{"name": "Case più grandi", "desc": "+%s%% abitanti alle case nel raggio", "stat": "near_citizens", "step": 0.05, "pct": true},
	],
	"porto": [
		{"name": "Più materiali", "desc": "+%s%% materiali", "stat": "materials", "step": 0.25, "pct": true},
		{"name": "Commercio", "desc": "+%s monete/s dalle merci", "stat": "goods_coins", "step": 5.0},
		{"name": "Meno rumore", "desc": "-%s infelicità alle case vicine", "stat": "unhappiness_less", "step": 2.0},
	],
	"raffineria": [
		{"name": "Più energia", "desc": "+%s%% energia", "stat": "energy", "step": 0.25, "pct": true},
		{"name": "Rete più lunga", "desc": "+%s lotti di raggio dell'energia", "stat": "radius", "step": 1.0},
		{"name": "Filtri", "desc": "-%s infelicità alle case vicine", "stat": "unhappiness_less", "step": 5.0},
	],
	"piazza": [
		{"name": "Più monete", "desc": "+%s%% monete", "stat": "coins", "step": 0.25, "pct": true},
		{"name": "Clienti da lontano", "desc": "+%s lotti di raggio clienti", "stat": "customer_range", "step": 1.0},
		{"name": "Clienti affezionati", "desc": "+%s%% in più per ogni casa cliente", "stat": "customer_bonus", "step": 0.05, "pct": true},
	],
	"belvedere": [
		{"name": "Più monete", "desc": "+%s%% monete", "stat": "coins", "step": 0.25, "pct": true},
		{"name": "Clienti da lontano", "desc": "+%s lotti di raggio clienti", "stat": "customer_range", "step": 1.0},
		{"name": "Clienti affezionati", "desc": "+%s%% in più per ogni casa cliente", "stat": "customer_bonus", "step": 0.05, "pct": true},
	],
}


## Testo dell'effetto di un ramo con "grades" gradi (per l'interfaccia)
static func branch_effect_text(br: Dictionary, grades: int) -> String:
	var v: float = br["step"] * grades
	var shown: float = v * 100.0 if br.get("pct", false) else v
	var num := ("%d" % roundi(shown)) if is_equal_approx(shown, roundf(shown)) else ("%.1f" % shown)
	return String(TranslationServer.translate(br["desc"])) % num


const BUILD_ORDER := ["strada", "casa", "negozio", "segheria", "centrale", "parco",
	"campo_solare", "torre_acqua", "porto", "raffineria", "piazza", "belvedere"]

# --- Minigiochi (Raccolta veloce e regole comuni; elenco completo più in basso) ---
# Eventi in città: un fumetto compare sopra un edificio legato al minigioco,
# resta per un tempo limitato e cliccandolo si gioca. Un solo evento alla volta.
# (valori iniziali proposti l'8 dicembre, da provare)
const EVENT_WAIT_MIN := 180.0          # attesa minima tra un evento e l'altro (3 minuti)
const EVENT_WAIT_MAX := 360.0          # attesa massima (6 minuti)
const EVENT_DURATION := 60.0           # secondi per cliccare il fumetto prima che sparisca
const EVENT_RETRY := 10.0              # se in città non c'è un posto adatto, riprova dopo 10 s
const MINIGAME_DURATION := 30.0        # secondi di una partita
const MINIGAME_TARGET_SCORE := 25      # pacchi presi per avere il premio massimo
const MINIGAME_MAX_MINUTES := 1.5      # premio massimo = 1,5 minuti di produzione attuale

# --- Grafica -------------------------------------------------------------
const CARS_PER_ROAD := 0.3     # macchine per lotto di strada collegato
const CARS_MAX := 40
const CAR_SPEED := 1.5         # lotti al secondo


# ===== Formule ==========================================================
# Le formule usano i numeri sopra. Cambiale qui se vuoi un'altra curva.

static func build_cost(type: String, owned: int) -> Vector2:
	# x = monete, y = materiali
	var d: Dictionary = BUILDINGS[type]
	var f := pow(d["build_growth"], owned)
	return Vector2(d["cost_coins"] * f, d["cost_materials"] * f)


static func upgrade_cost(type: String, level: int) -> Vector2:
	# costo per passare da "level" a "level + 1" (strade; e rimborso dei vecchi livelli)
	var d: Dictionary = BUILDINGS[type]
	var f := pow(d["upgrade_growth"], level - 1)
	return Vector2(d["upgrade_coins"] * f, d["upgrade_materials"] * f)


static func max_level(type: String) -> int:
	return BUILDINGS[type].get("max_level", 1)


## Costo del prossimo grado di un ramo ("grade" = gradi già comprati in quel ramo)
static func branch_cost(type: String, grade: int) -> Vector2:
	var d: Dictionary = BUILDINGS[type]
	var f: float = BRANCH_COST_MULT[grade]
	return Vector2(d["branch_coins"] * f, d["branch_materials"] * f)


static func happiness_mult(h: float) -> float:
	# felicità 0 -> x0.5, 50 -> x1.0, 100 -> x1.25 (mai zero: niente game over)
	if h < 50.0:
		return 0.5 + h / 100.0
	return 1.0 + (h - 50.0) / 200.0


static func energy_mult(produced: float, used: float) -> float:
	# se l'energia non basta gli edifici coperti rendono meno, minimo 25%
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


# ===== Prestige: fondare una nuova città in un'altra regione =============
# Si sblocca quando hai comprato TUTTI i quartieri della regione (4, in Montagna 3).
# Punti prestigio guadagnati = floor(PRESTIGE_K * (monete totali / PRESTIGE_BASE) ^ PRESTIGE_EXP)
# L'esponente sotto 1 dà rendimenti decrescenti: il doppio delle monete non dà il doppio dei punti.
const PRESTIGE_BASE := 200000.0
const PRESTIGE_EXP := 0.55
const PRESTIGE_K := 2.0

# Regioni. Modificatori:
#   shop       : moltiplica le monete dei negozi
#   materials  : moltiplica i materiali
#   happiness  : si somma alla felicità di base delle case
#   blocked    : quartieri che in quella regione non esistono (meno spazio)
# Regole (cambiano come conviene costruire, non solo i numeri):
#   no_competition : i negozi non si fanno concorrenza (si possono mettere attaccati)
#   cluster_mult   : moltiplica il bonus zona industriale delle fabbriche
#   group_size     : edifici uguali attaccati che servono per un isolato (normale: GROUP_SIZE)
#   city           : si può scegliere dalla città n. "city" in poi
const REGIONS := {
	"pianura": {"name": "Pianura", "desc": "Nessun bonus, nessun limite: la regione di partenza.",
		"shop": 1.0, "materials": 1.0, "happiness": 0.0, "blocked": [], "city": 1},
	"costa": {"name": "Costa", "desc": "Turisti: negozi +25% e nessuna concorrenza tra negozi.",
		"shop": 1.25, "materials": 1.0, "happiness": 0.0, "blocked": [], "no_competition": true, "city": 2},
	"montagna": {"name": "Montagna", "desc": "Cave e boschi: materiali +50% e zona industriale doppia, ma solo 3 quartieri.",
		"shop": 1.0, "materials": 1.5, "happiness": 0.0, "blocked": [Vector2i(1, 1)], "cluster_mult": 2.0, "city": 3},
	"collina": {"name": "Collina", "desc": "Aria buona: +10 felicità e isolati da 3 edifici invece di 4.",
		"shop": 1.0, "materials": 1.0, "happiness": 10.0, "blocked": [], "group_size": 3, "city": 4},
}
const REGION_ORDER := ["pianura", "costa", "montagna", "collina"]

# Albero dei bonus permanenti, comprati con i punti prestigio.
# cost: costo del primo livello; il livello N costa cost * N.  max: livello massimo.
# city: si può comprare solo dalla città n. "city" in poi (sblocchi a ogni nuova città; assente = da subito).
# value: effetto per livello (vedi la descrizione).
const PRESTIGE_TREE := {
	"produzione": {"name": "Città efficiente", "desc": "+%d%% a tutta la produzione", "value": 25.0, "pct": true, "cost": 2, "max": 25},
	"costi": {"name": "Appalti furbi", "desc": "-%d%% al costo di edifici e potenziamenti", "value": 5.0, "pct": true, "cost": 2, "max": 6},
	"materiali": {"name": "Filiera corta", "desc": "+%d%% ai materiali", "value": 15.0, "pct": true, "cost": 1, "max": 15},
	"energia": {"name": "Rete migliore", "desc": "+%d energia all'ingresso", "value": 15.0, "pct": false, "cost": 1, "max": 10, "city": 3},
	"partenza": {"name": "Fondi iniziali", "desc": "+%d monete all'inizio di ogni città", "value": 500.0, "pct": false, "cost": 1, "max": 10},
	"minigiochi": {"name": "Feste in piazza", "desc": "+%d%% ai premi dei minigiochi", "value": 20.0, "pct": true, "cost": 2, "max": 5, "city": 4},
	"eventi": {"name": "Città vivace", "desc": "-%d%% di attesa tra un fumetto minigioco e l'altro", "value": 10.0, "pct": true, "cost": 3, "max": 3, "city": 4},
	"offline": {"name": "Sindaco in ferie", "desc": "+%d ore massime di produzione a gioco chiuso", "value": 2.0, "pct": false, "cost": 2, "max": 4, "city": 3},
}
const PRESTIGE_TREE_ORDER := ["produzione", "costi", "materiali", "energia", "partenza", "minigiochi", "eventi", "offline"]


static func prestige_gain(coins_total: float) -> int:
	return floori(PRESTIGE_K * pow(coins_total / PRESTIGE_BASE, PRESTIGE_EXP))


static func tree_cost(node: String, current_level: int) -> int:
	return PRESTIGE_TREE[node]["cost"] * (current_level + 1)


# ===== Minigiochi =========================================================
# Si sbloccano uno alla volta quando le monete guadagnate (nella città attuale)
# superano "unlock", ma solo dalla città n. "city" in poi; una volta sbloccati restano anche dopo il prestige.
# Il premio è "minuti di produzione attuale" * il risultato della partita (da 0 a 1).
const MINIGAMES := {
	"pacchi": {"name": "Raccolta veloce", "kind": "Riflessi", "unlock": 2000.0, "city": 1,
		"desc": "Muovi il furgone (mouse, frecce o A/D) e prendi i pacchi: i fragili valgono doppio. Evita i sacchi (-3 punti). Più prese di fila = moltiplicatore.", "script": "res://scripts/minigames/mg_catch.gd"},
	"traffico": {"name": "Traffico all'incrocio", "kind": "Riflessi", "unlock": 20000.0, "city": 1,
		"desc": "Clic su un incrocio per cambiare il semaforo. Non fermare l'ambulanza. Scontro: clic sul carro attrezzi. Coda fino al bordo = -1 vita.", "script": "res://scripts/minigames/mg_traffic.gd"},
	"tubi": {"name": "Collega i tubi", "kind": "Puzzle", "unlock": 50000.0, "city": 1,
		"desc": "Clic su un tubo per ruotarlo. L'acqua parte da sola: portala a tutte le case. I tubi già bagnati non girano più.", "script": "res://scripts/minigames/mg_pipes.gd"},
	"blackout": {"name": "Blackout", "kind": "Riflessi", "unlock": 100000.0, "city": 2,
		"desc": "Ripara prima che la casa si spenga: cavo = 1 clic, trasformatore = tieni premuto, centrale = interruttori 1-2-3 in ordine.", "script": "res://scripts/minigames/mg_blackout.gd"},
	"mercato": {"name": "Tre in fila al mercato", "kind": "Puzzle", "unlock": 200000.0, "city": 2,
		"desc": "Scambia merci vicine per allinearne tre uguali e completa gli ordini dei clienti.", "script": "res://scripts/minigames/mg_market.gd"},
	"piano": {"name": "Piano del quartiere", "kind": "Puzzle", "unlock": 400000.0, "city": 3,
		"desc": "Trascina un pezzo nella griglia (R per ruotarlo). Righe e colonne piene si svuotano e danno punti, doppi se tutte dello stesso tipo.", "script": "res://scripts/minigames/mg_plan.gd"},
	"drone": {"name": "Foto dal drone", "kind": "Osservazione", "unlock": 1500000.0, "city": 4,
		"desc": "Trova le differenze tra le due foto del tuo quartiere e cliccale.", "script": "res://scripts/minigames/mg_drone.gd"},
	"bici": {"name": "Consegne in bici", "kind": "Percorso", "unlock": 3000000.0, "city": 5,
		"desc": "Clicca o trascina sulle strade accanto alla bici e passa sui lotti rossi. Meno passi fai, più guadagni.", "script": "res://scripts/minigames/mg_bike.gd"},
}
# Dove compare il fumetto di ogni minigioco: tipi di edificio, in ordine di preferenza
# (si usa il primo tipo presente in città). "incrocio" = strada con 3 o 4 uscite.
# Se in città non c'è nessuno di questi, il minigioco non esce finché non ci sarà.
const MINIGAME_SPOTS := {
	"pacchi": ["negozio"],
	"traffico": ["incrocio", "strada"],
	"tubi": ["torre_acqua", "casa"],
	"blackout": ["centrale", "raffineria", "campo_solare"],
	"mercato": ["piazza", "negozio"],
	"piano": ["casa"],
	"drone": ["belvedere", "parco", "casa"],
	"bici": ["casa"],
}
const MINIGAME_ORDER := ["pacchi", "traffico", "tubi", "blackout", "mercato", "piano", "drone", "bici"]

# Raccolta veloce: furgoncino che prende i pacchi
const CATCH_DURATION := 30.0
const CATCH_TARGET := 60               # punti per il premio pieno
const CATCH_POINTS := 1                # punti di un pacco normale (il fragile vale il doppio)
const CATCH_FRAGILE_CHANCE := 0.2      # probabilità che un oggetto sia un pacco fragile
const CATCH_TRASH_CHANCE := 0.15       # probabilità di un sacco della spazzatura (città piccola)
const CATCH_TRASH_CHANCE_HARD := 0.25  # ... con tutti i quartieri
const CATCH_TRASH_PENALTY := 3         # punti tolti prendendo un sacco
const CATCH_STREAK_STEP := 5           # prese di fila per salire di moltiplicatore
const CATCH_MULT_MAX := 3
const CATCH_SPAWN_EVERY := 0.6         # secondi tra un oggetto e l'altro (scende fino al 60% a fine partita)
const CATCH_FALL_SPEED := 260.0        # pixel al secondo (sale del 30% a fine partita)
const CATCH_HARD_SPEED_MULT := 1.4     # con tutti i quartieri cade tutto 1,4 volte più veloce
const CATCH_VAN_SPEED := 1100.0        # pixel al secondo del furgone
# Traffico
const TRAFFIC_DURATION := 30.0
const TRAFFIC_TARGET := 25             # punti per il premio pieno (1 punto per auto passata)
const TRAFFIC_CRASH_PENALTY := 3       # punti tolti per ogni scontro
const TRAFFIC_LIVES := 3               # code arrivate al bordo prima che la partita finisca
const TRAFFIC_SPAWN_EVERY := 0.8       # secondi tra un'auto e l'altra (in media)
const TRAFFIC_SPEED := 170.0           # pixel al secondo
const TRAFFIC_STRAIGHT_CHANCE := 0.5   # probabilità di andare dritto (il resto metà destra, metà sinistra)
const TRAFFIC_RUSH_START := 0.75       # l'ora di punta comincia a 3/4 della partita
const TRAFFIC_RUSH_MULT := 0.5         # nell'ora di punta le auto arrivano il doppio più spesso
const TRAFFIC_AMBULANCE_CHANCE := 0.08 # probabilità che un'auto nuova sia un'ambulanza
const TRAFFIC_AMBULANCE_PENALTY := 3   # punti tolti ogni volta che l'ambulanza si ferma
const TRAFFIC_AMBULANCE_BONUS := 3     # punti per un'ambulanza che esce dallo schermo
const TRAFFIC_HARD_MULT := 0.7         # con tutti i quartieri le auto arrivano x0.7 del tempo
# Tubi
const PIPES_DURATION := 60.0
const PIPES_SIZES := [4, 5, 5, 6, 6, 7, 7]  # lato di ogni griglia, una dopo l'altra (poi resta l'ultimo)
const PIPES_TARGETS_START := 2         # case nella prima griglia, +1 per ogni griglia
const PIPES_TARGETS_MAX := 5
const PIPES_START_DELAY := 4.0         # secondi prima che l'acqua parta
const PIPES_FLOW_STEP := 0.6           # secondi per avanzare di una cella
const PIPES_LEAK_GRACE := 1.2          # secondi di acqua ferma prima che la griglia finisca
const PIPES_GRID_BONUS := 2            # punti in più per una griglia con tutte le case
const PIPES_TARGET := 20               # punti per il premio pieno (1 punto per casa con l'acqua)
const PIPES_HARD_MULT := 0.7           # con tutti i quartieri attesa e passi dell'acqua x0.7
# Blackout: guasti da riparare prima che la casa si spenga.
# Prima metà della partita un guasto alla volta, dalla metà anche due insieme.
const BLACKOUT_DURATION := 30.0
const BLACKOUT_TARGET := 15            # guasti riparati per il premio pieno
const BLACKOUT_TIME_CABLE := 3.0       # secondi per riparare un cavo staccato (1 clic)
const BLACKOUT_TIME_TRANSFORMER := 3.5 # secondi per un trasformatore bruciato (tieni premuto)
const BLACKOUT_TIME_PLANT := 5.0       # secondi per un guasto alla centrale (interruttori 1-2-3)
const BLACKOUT_HOLD := 1.0             # secondi da tenere premuto sul trasformatore
const BLACKOUT_CHANCE_TRANSFORMER := 0.3   # probabilità che il guasto sia un trasformatore
const BLACKOUT_CHANCE_PLANT := 0.15        # probabilità che il guasto sia alla centrale
const BLACKOUT_PLANT_HOUSES := 3       # case che si spengono se la centrale non viene riparata
const BLACKOUT_DARK_TIME := 3.0        # secondi che una casa resta al buio
const BLACKOUT_GAP_MIN := 0.4          # pausa (secondi) prima del guasto successivo
const BLACKOUT_GAP_MAX := 1.0
const BLACKOUT_HARD_MULT := 0.6        # città con tutti i quartieri: tempi e pause x0.6
# Mercato
const MARKET_SIZE := 7
const MARKET_KINDS := 5
const MARKET_KINDS_HARD := 6           # tipi di merce da metà dei quartieri in su
const MARKET_MOVES := 15
const MARKET_TARGET := 100             # punti per il premio pieno (1 punto per merce x cascata)
const MARKET_CASCADE_MAX := 4          # moltiplicatore massimo delle cascate
const MARKET_ORDERS := 2               # ordini dei clienti aperti insieme
const MARKET_ORDER_MIN := 8            # merci chieste da un ordine (minimo e massimo)
const MARKET_ORDER_MAX := 14
const MARKET_ORDER_HARD_MULT := 1.3    # con tutti i quartieri gli ordini sono 1,3 volte più grandi
const MARKET_ORDER_BONUS := 10         # punti per un ordine completato
const MARKET_FALL_SPEED := 9.0         # celle al secondo dell'animazione di caduta
# Piano del quartiere
const PLAN_SIZE := 8
const PLAN_DURATION := 60.0
const PLAN_LINE_POINTS := 10           # punti per una riga o colonna svuotata (doppi se tutta dello stesso tipo)
const PLAN_TARGET := 250               # punti per il premio pieno (1 punto per casella messa)
const PLAN_BIG_CHANCE := 0.1           # probabilità di un pezzo grande (città piccola)
const PLAN_BIG_CHANCE_HARD := 0.35     # ... con tutti i quartieri
# Foto dal drone
const DRONE_DIFFERENCES := 5
const DRONE_DIFFERENCES_HARD := 7      # differenze con tutti i quartieri
const DRONE_DURATION := 45.0
const DRONE_DISTANCE := 7.5            # lotti tra il drone e il punto che fotografa
const DRONE_EDGE_MARGIN := 6.0         # lotti minimi tra il punto fotografato e il bordo della mappa
const DRONE_HIT_RADIUS := 0.06         # quanto vicino deve essere il clic (frazione della larghezza della foto)
const DRONE_MIN_HEIGHT := 0.25         # decorazioni più basse di così non contano (ciuffi d'erba)
# Consegne in bici
const BIKE_DELIVERIES := 4
const BIKE_DURATION := 60.0


# ===== Obiettivi e traguardi ===============================================
const OBJECTIVES_ACTIVE := 3
# Premio degli obiettivi: minuti di produzione.
const OBJECTIVE_REWARD_MINUTES := 3.0
# Ogni traguardo permanente dà questo bonus a tutta la produzione (resta dopo il prestige).
const ACHIEVEMENT_BONUS := 0.02   # +2%

# --- Abitanti che camminano (solo grafica) ---
const WALKERS_PER_CITIZENS := 20.0   # un passante ogni 20 abitanti
const WALKERS_MAX := 40
const WALKER_SPEED := 0.5            # lotti al secondo

# --- Specializzazioni della città (3 alberi, se ne scelgono al massimo 2) ---
# Si azzerano a ogni nuova città. Si aprono dopo il primo quartiere comprato.
# Punti: il primo appena si aprono, poi uno ogni volta che le monete guadagnate in questa città
# crescono di SPEC_POINT_FACTOR volte rispetto a quando si sono aperte (così arrivano uno alla volta).
const SPEC_POINT_FACTOR := 1.5
const SPEC_UNLOCK_DISTRICTS := 2       # quartieri posseduti (il primo è gratis)
const SPEC_MAX_TREES := 2
const SPEC_TIER_NEED := [0, 2, 5]      # punti già spesi nell'albero per aprire il livello 1, 2, 3
const SPEC_LOOK_NODES := [2, 4, 8]     # nodi comprati nell'albero per arrivare al look 1, 2, 3
const SPEC_TREES := {
	"eco": {"name": "Città ecologica", "desc": "Verde, energia pulita, abitanti felici."},
	"industria": {"name": "Città industriale", "desc": "Fabbriche e materiali a volontà, un po' di fumo."},
	"turismo": {"name": "Città turistica", "desc": "Turisti, negozi e piazze piene."},
}
const SPEC_TREE_ORDER := ["eco", "industria", "turismo"]
# effect: valori che si sommano (0.15 = +15%). Chiavi usate in economy.gd:
# prod, shop, materials, tax, citizens, energy, park, unhappiness, happiness (punti), entrance_energy (punti),
# customers (bonus clienti in più per casa), viale, cluster, minigame,
# happy_tax (tasse in più in proporzione alla felicità sopra 50: 0.5 = +50% a felicità 100)
# Il testo "desc" ripete i numeri: se cambi un effetto, cambia anche il testo (e la traduzione in lang_en.gd).
const SPEC_NODES := {
	"eco_tetti": {"tree": "eco", "tier": 0, "name": "Tetti solari", "desc": "+15% energia da centrali, campo solare e raffineria", "effect": {"energy": 0.15}},
	"eco_alberi": {"tree": "eco", "tier": 0, "name": "Strade alberate", "desc": "+5 felicità in tutte le case. Tasse in più se la felicità media supera 50: fino a +50% a felicità 100", "effect": {"happiness": 5.0, "happy_tax": 0.5}},
	"eco_riciclo": {"tree": "eco", "tier": 0, "name": "Raccolta differenziata", "desc": "-25% infelicità da industrie e centrali", "effect": {"unhappiness": -0.25}},
	"eco_parchi": {"tree": "eco", "tier": 1, "name": "Parchi curati", "desc": "+50% alla felicità data da parchi e torre dell'acqua", "effect": {"park": 0.5}},
	"eco_solare": {"tree": "eco", "tier": 1, "name": "Campo solare", "desc": "Sblocca il Campo solare (uno per città): tanta energia e non disturba le case", "effect": {}},
	"eco_orti": {"tree": "eco", "tier": 1, "name": "Orti urbani", "desc": "+10% abitanti in ogni casa", "effect": {"citizens": 0.1}},
	"eco_zero": {"tree": "eco", "tier": 2, "name": "Zero emissioni", "desc": "-50% infelicità da industrie e centrali", "effect": {"unhappiness": -0.5}},
	"eco_acqua": {"tree": "eco", "tier": 2, "name": "Torre dell'acqua", "desc": "Sblocca la Torre dell'acqua (una per città): tanta felicità alle case intorno", "effect": {}},
	"ind_turni": {"tree": "industria", "tier": 0, "name": "Turni extra", "desc": "+20% materiali", "effect": {"materials": 0.2}},
	"ind_rete": {"tree": "industria", "tier": 0, "name": "Rete pesante", "desc": "+20 energia all'ingresso", "effect": {"entrance_energy": 20.0}},
	"ind_distretto": {"tree": "industria", "tier": 0, "name": "Distretto industriale", "desc": "Zona industriale: +10% in più per ogni fabbrica vicina", "effect": {"cluster": 0.1}},
	"ind_carbone": {"tree": "industria", "tier": 1, "name": "Centrali a carbone", "desc": "+30% energia da centrali, campo solare e raffineria, ma +25% infelicità da industrie e centrali", "effect": {"energy": 0.3, "unhappiness": 0.25}},
	"ind_porto": {"tree": "industria", "tier": 1, "name": "Porto container", "desc": "Sblocca il Porto container (uno per città): tanti materiali, ma disturba le case vicine", "effect": {}},
	"ind_catena": {"tree": "industria", "tier": 1, "name": "Catena di montaggio", "desc": "+30% materiali", "effect": {"materials": 0.3}},
	"ind_ciminiere": {"tree": "industria", "tier": 2, "name": "Ciminiere giganti", "desc": "+50% materiali, ma +25% infelicità da industrie e centrali", "effect": {"materials": 0.5, "unhappiness": 0.25}},
	"ind_raffineria": {"tree": "industria", "tier": 2, "name": "Raffineria", "desc": "Sblocca la Raffineria (una per città): enorme energia, ma rende molto infelici le case intorno", "effect": {}},
	"tur_souvenir": {"tree": "turismo", "tier": 0, "name": "Negozi di souvenir", "desc": "+15% monete da negozi, piazza e grattacielo", "effect": {"shop": 0.15}},
	"tur_passeggiate": {"tree": "turismo", "tier": 0, "name": "Passeggiate", "desc": "Viali: +20% in più ai negozi che li toccano", "effect": {"viale": 0.2}},
	"tur_bnb": {"tree": "turismo", "tier": 0, "name": "Bed and breakfast", "desc": "+20% tasse dagli abitanti", "effect": {"tax": 0.2}},
	"tur_guide": {"tree": "turismo", "tier": 1, "name": "Guide turistiche", "desc": "Clienti: +10% in più per ogni casa raggiungibile dai negozi", "effect": {"customers": 0.1}},
	"tur_piazza": {"tree": "turismo", "tier": 1, "name": "Piazza del mercato", "desc": "Sblocca la Piazza del mercato (una per città): tante monete, senza concorrenza", "effect": {}},
	"tur_feste": {"tree": "turismo", "tier": 1, "name": "Sagre e feste", "desc": "+25% ai premi dei minigiochi", "effect": {"minigame": 0.25}},
	"tur_cartolina": {"tree": "turismo", "tier": 2, "name": "Città da cartolina", "desc": "+10% a tutta la produzione", "effect": {"prod": 0.1}},
	"tur_belvedere": {"tree": "turismo", "tier": 2, "name": "Grattacielo panoramico", "desc": "Sblocca il Grattacielo panoramico (uno per città): moltissime monete, senza concorrenza", "effect": {}},
}


static func spec_points_earned(coins_total: float, start: float) -> int:
	if start < 0.0:
		return 0
	return floori(log(maxf(coins_total, start) / maxf(start, 1.0)) / log(SPEC_POINT_FACTOR)) + 1


## Monete totali a cui arriva il prossimo punto specializzazione
static func spec_next_point(coins_total: float, start: float) -> float:
	return maxf(start, 1.0) * pow(SPEC_POINT_FACTOR, spec_points_earned(coins_total, start))