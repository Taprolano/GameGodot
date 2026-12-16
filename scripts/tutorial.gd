extends PanelContainer
## Tutorial guidato dei primi minuti: un riquadro in alto al centro con un passo
## alla volta. Alcuni passi vanno avanti da soli quando fai la cosa richiesta,
## gli altri con il pulsante "Avanti". Si può saltare; dal pannello debug si rifà.

const B = preload("res://scripts/balance.gd")
const CityView = preload("res://scripts/city_view.gd")

var city: CityView

# Ogni passo: [titolo, testo, condizione ("" = serve il pulsante Avanti)]
const STEPS := [
	["Benvenuto, sindaco!", "Questa è la tua città. Muovi la vista con WASD, ruota con Q/E (o tasto destro trascinato), zoom con la rotellina.", ""],
	["Le strade", "A sinistra c'è l'ingresso della città. Scegli Strada nella barra in basso, poi tieni premuto e trascina partendo dall'ingresso. Costruisci almeno 4 lotti di strada.", "roads"],
	["Le case", "Le case danno abitanti: pagano tasse e lavorano. Scegli Casa e mettila accanto alla strada (deve toccarla, altrimenti resta ferma con un ! rosso).", "house"],
	["I negozi", "I negozi producono monete: +20% per ogni casa raggiungibile entro 4 lotti di strada, -15% per ogni altro negozio vicino. Mentre scegli il posto i lotti si colorano: verde = il posto migliore. Costruisci un negozio.", "shop"],
	["Guarda i bonus", "Premi Esc per smettere di costruire, poi clicca il tuo negozio: a destra vedi quanto produce e tutti i bonus e malus.", "select_shop"],
	["Potenzia", "Nello stesso pannello ci sono i potenziamenti: 3 rami da 5 gradi. Ogni grado vale per tutti gli edifici di quel tipo, anche quelli che costruirai dopo, ma fa salire un po' i lavoratori e l'energia che servono. Un ramo completo cambia l'aspetto dell'edificio. Compra un grado.", "upgrade"],
	["Gli obiettivi", "In alto a sinistra ci sono 3 obiettivi: completali per avere le monete di 3 minuti di produzione. Sotto c'è il pulsante Traguardi: ogni traguardo dà +2% a tutta la produzione, per sempre.", ""],
	["Cosa arriva dopo", "Con le monete guadagnate si sbloccano la fabbrica (materiali per comprare quartieri, ma rende infelici le case vicine), la centrale (energia entro 5 lotti) e il parco (felicità). Il prezzo di sblocco è scritto sui pulsanti. Puoi anche selezionare una strada e trasformarla in viale: i negozi che lo toccano rendono +30%. Quando compri un nuovo quartiere si aprono le specializzazioni (pulsante in alto a destra).", ""],
	["La vista a colori", "Premi V (o il pulsante Vista) per vedere la mappa colorata per felicità, energia e collegamenti. Provala ora.", "overlay"],
	["I minigiochi", "Ogni tanto sopra un edificio compare un fumetto: cliccalo prima che sparisca per giocare un minigioco e avere minuti di produzione. Il primo si sblocca a 2.000 monete guadagnate.", ""],
	["Il prestige", "Quando hai comprato tutti i quartieri, il pulsante Prestigio in alto a destra ti fa fondare una nuova città in un'altra regione: riparti da zero, ma con punti da spendere in bonus permanenti. Buon divertimento!", ""],
]

var _title: Label
var _text: Label
var _next: Button
var _step_chip: PanelContainer


func _ready() -> void:
	# stile dal mockup "HUD di gioco": pannello con bordo giallo, chip col numero del passo
	theme_type_variation = "TutorialPanel"
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	custom_minimum_size = Vector2(560, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	v.add_child(top)
	_title = Ui.label("", "SubtitleLabel")
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_title)
	_step_chip = Ui.chip("", "off")
	top.add_child(_step_chip)
	_text = Ui.label("", "", true)
	_text.custom_minimum_size = Vector2(510, 0)
	v.add_child(_text)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	var skip := Ui.button(tr("Salta il tutorial"), "", "", 40)
	skip.pressed.connect(_skip)
	row.add_child(skip)
	_next = Ui.button(tr("Avanti"), "PrimaryButton", "", 40)
	_next.custom_minimum_size.x = 120
	_next.pressed.connect(_advance)
	row.add_child(_next)
	Settings.changed.connect(_show)
	tree_exiting.connect(func(): Settings.changed.disconnect(_show))
	_show()


## Il tutorial si vede se non è finito e non è spento nelle opzioni
func active() -> bool:
	return Settings.tutorial and Game.tutorial_step < STEPS.size()


func _show() -> void:
	if not active():
		visible = false
		return
	visible = true
	var s: Array = STEPS[Game.tutorial_step]
	_title.text = tr(s[0])
	_text.text = tr(s[1])
	Ui.set_chip(_step_chip, "%d/%d" % [Game.tutorial_step + 1, STEPS.size()], "off")
	_next.visible = s[2] == ""
	_next.text = tr("Fine") if Game.tutorial_step == STEPS.size() - 1 else tr("Avanti")
	# centrato sotto la barra in alto
	position = Vector2((get_viewport_rect().size.x - size.x) / 2.0, 52)


func _process(_delta: float) -> void:
	if not visible:
		return
	position.x = (get_viewport_rect().size.x - size.x) / 2.0
	var cond: String = STEPS[Game.tutorial_step][2]
	if cond != "" and _done(cond):
		_advance()


func _done(cond: String) -> bool:
	var e = Game.eco
	match cond:
		"roads":
			return e.count_of("strada") >= 5   # l'ingresso + 4
		"house":
			for p in e.active:
				if e.buildings[p]["type"] == "casa":
					return true
		"shop":
			for p in e.active:
				if e.buildings[p]["type"] == "negozio":
					return true
		"select_shop":
			return city.mode == CityView.Mode.SELECT and e.type_at(city.selected) == "negozio"
		"upgrade":
			for t in e.branches:
				if e.branch_total(t) > 0:
					return true
		"overlay":
			return city.overlay != CityView.Overlay.NONE
	return false


## Durante i primi passi si può costruire solo quello che il tutorial chiede
## (così non si riempie la città di case prima di aver visto i negozi).
const ALLOWED := {
	"": [],
	"roads": ["strada"],
	"house": ["casa", "strada"],
	"shop": ["negozio", "strada"],
	"select_shop": [],
	"upgrade": [],
}


func restricting() -> bool:
	if not active():
		return false
	for i in range(Game.tutorial_step, STEPS.size()):
		if STEPS[i][2] == "upgrade":
			return true   # finché non si arriva oltre il passo "Potenzia"
	return false


func build_allowed(type: String) -> bool:
	if not restricting():
		return true
	var cond: String = STEPS[Game.tutorial_step][2]
	return ALLOWED.get(cond, []).has(type)


## Il pulsante che il tutorial chiede di usare (per evidenziarlo)
func highlighted(type: String) -> bool:
	if not restricting():
		return false
	var cond: String = STEPS[Game.tutorial_step][2]
	var list: Array = ALLOWED.get(cond, [])
	return not list.is_empty() and list[0] == type


func _advance() -> void:
	Game.tutorial_step += 1
	Game.save_game()
	_show()


func _skip() -> void:
	Game.tutorial_step = STEPS.size()
	Game.save_game()
	_show()


func restart() -> void:
	Game.tutorial_step = 0
	if not Settings.tutorial:
		Settings.set_option("tutorial", true)   # rifarlo vuol dire riaccenderlo
	_show()
