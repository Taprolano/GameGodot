extends Control
## Finestra delle opzioni, la stessa nel menu principale e in partita.
## Quattro schede (Gioco, Video, Audio, Comandi); ogni modifica si applica e si salva subito
## tramite l'autoload Settings. In fondo: Ripristina predefinite e, solo dal menu
## principale, Azzera progressi.

signal closed

const W := 780.0               # larghezza e altezza della finestra (riferimento 1600x900)
const H := 640.0
const TABS := ["Gioco", "Video", "Audio", "Comandi"]

## Facoltativo: se impostato compare la riga "Azzera progressi" (solo nel menu principale)
var on_reset_progress := Callable()
var reset_progress_enabled := true

var _tab := 0
var _win: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo \
			and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	closed.emit()
	queue_free()


## Ridisegna tutto (dopo un cambio di lingua, di dimensione o di qualità)
func _build() -> void:
	for c in get_children():
		c.queue_free()
	_win = Control.new()
	_win.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_win.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_win)
	var vp := get_viewport_rect().size
	var margin := Vector2(maxf(16.0, (vp.x - W) / 2.0), maxf(16.0, (vp.y - H) / 2.0))
	var w: Dictionary = Ui.make_window(_win, tr("Opzioni"), "settings", _close, margin)
	var body: VBoxContainer = w["body"]

	# schede: pulsanti come quelli della barra di costruzione (selezionato = incassato)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	body.add_child(tabs)
	for i in TABS.size():
		var b := Button.new()
		b.text = tr(TABS[i])
		b.theme_type_variation = "BuildButton"
		b.add_theme_font_size_override("font_size", 16)
		b.toggle_mode = true
		b.button_pressed = i == _tab
		b.custom_minimum_size = Vector2(130, 36)
		b.pressed.connect(func():
			_tab = i
			_build())
		tabs.add_child(b)

	var inset := PanelContainer.new()
	inset.theme_type_variation = "InsetPanel"
	inset.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(inset)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	inset.add_child(scroll)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 4)
	scroll.add_child(v)
	match _tab:
		0: _build_game(v)
		1: _build_video(v)
		2: _build_audio(v)
		3: _build_controls(v)

	# in fondo: ripristina, azzera (solo menu principale), chiudi
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 10)
	body.add_child(bottom)
	var defaults := Ui.button(tr("Ripristina predefinite"), "", "", 40)
	defaults.pressed.connect(func():
		Ui.confirm(self, tr("Ripristina predefinite"), tr("Tutte le opzioni tornano come all'inizio (la lingua resta questa). Vuoi continuare?"),
			tr("Sì, ripristina"), tr("No"), func():
				Settings.reset_defaults()
				_build()))
	bottom.add_child(defaults)
	if on_reset_progress.is_valid():
		var reset := Ui.button(tr("Azzera progressi"), "NegativeButton", "", 40)
		reset.disabled = not reset_progress_enabled
		reset.pressed.connect(on_reset_progress)
		bottom.add_child(reset)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(spacer)
	var back := Ui.button(tr("Chiudi"), "PrimaryButton", "", 40)
	back.custom_minimum_size.x = 140
	back.pressed.connect(_close)
	bottom.add_child(back)


# ---------------------------------------------------------------- schede
func _build_game(v: VBoxContainer) -> void:
	var codes := Settings.LANGUAGES.keys()
	var names: Array = []
	for c in codes:
		names.append(Settings.LANGUAGES[c])
	_choice(v, tr("Lingua"), names, codes.find(Settings.language), func(i: int):
		Settings.set_option("language", codes[i])
		Game.eco.recompute()   # le note degli edifici vengono riscritte nella nuova lingua
		_build(), false)
	_toggle(v, tr("Tutorial"), "tutorial",
		tr("Spento: il tutorial non compare più, neanche nelle partite nuove. Riacceso, riprende da dove eri."))
	_toggle(v, tr("Fumetti dei minigiochi in città"), "show_events",
		tr("Spento: non compaiono più eventi, quindi niente minigiochi."))
	_toggle(v, tr("Abitanti che camminano"), "show_walkers", tr("Spenti aiutano i PC lenti."))
	_toggle(v, tr("Auto in strada"), "show_cars", tr("Spente aiutano i PC lenti."))
	_choice(v, tr("Formato dei numeri"), Settings.NUMBER_NAMES, Settings.number_format, func(i: int):
		Settings.set_option("number_format", i))
	var scales: Array = []
	for s in Settings.UI_SCALES:
		scales.append("%d%%" % roundi(s * 100))
	_choice(v, tr("Dimensione interfaccia"), scales, Settings.ui_scale, func(i: int):
		Settings.set_option("ui_scale", i)
		_build(), false)


func _build_video(v: VBoxContainer) -> void:
	_choice(v, tr("Modalità schermo"), Settings.WINDOW_NAMES, Settings.window_mode, func(i: int):
		Settings.set_option("window_mode", i)
		_build())
	var res: Array = []
	for r in Settings.RESOLUTIONS:
		res.append("%d x %d" % [r.x, r.y])
	var rb := _choice(v, tr("Risoluzione della finestra"), res, Settings.resolution, func(i: int):
		Settings.set_option("resolution", i), false)
	rb.disabled = Settings.window_mode != 0
	_toggle(v, tr("Sincronizzazione verticale (VSync)"), "vsync")
	var fps: Array = []
	for f in Settings.FPS_LIMITS:
		fps.append(tr("Illimitato") if f == 0 else str(f))
	_choice(v, tr("Limite FPS"), fps, Settings.fps_limit, func(i: int):
		Settings.set_option("fps_limit", i), false)
	_choice(v, tr("Qualità grafica"), Settings.QUALITY_NAMES, Settings.quality, func(i: int):
		Settings.set_quality(i)
		Settings.set_option("quality", i)
		_build())
	var custom := Settings.quality == Settings.QUALITY_CUSTOM
	var sh := _toggle(v, tr("Ombre"), "shadows")
	sh.disabled = not custom
	_dim(sh, not custom)
	sh.button_pressed = Settings.shadows_on()
	var ao := _toggle(v, tr("Ombreggiatura negli angoli (SSAO)"), "ssao")
	ao.disabled = not custom
	_dim(ao, not custom)
	ao.button_pressed = Settings.ssao_on()
	var aa := _choice(v, tr("Antialiasing"), Settings.AA_NAMES, Settings.aa_level(), func(i: int):
		Settings.set_option("antialias", i), false)
	aa.disabled = not custom
	if not custom:
		v.add_child(_note(tr("Ombre, SSAO e antialiasing si scelgono uno per uno con la qualità \"Personalizzata\".")))


func _build_audio(v: VBoxContainer) -> void:
	v.add_child(_note(tr("Il gioco non ha ancora musica né effetti sonori: i volumi sono pronti per quando arriveranno.")))
	_slider(v, tr("Volume generale"), "vol_master")
	_slider(v, tr("Musica"), "vol_music")
	_slider(v, tr("Effetti sonori"), "vol_sfx")
	_toggle(v, tr("Silenzia quando il gioco non è in primo piano"), "mute_unfocused")


func _build_controls(v: VBoxContainer) -> void:
	var speeds: Array = []
	for s in Settings.CAM_SPEEDS:
		speeds.append("x%s" % str(s))
	_choice(v, tr("Velocità di rotazione"), speeds, Settings.cam_rotate, func(i: int):
		Settings.set_option("cam_rotate", i), false)
	_choice(v, tr("Velocità di spostamento"), speeds, Settings.cam_pan, func(i: int):
		Settings.set_option("cam_pan", i), false)
	_choice(v, tr("Velocità dello zoom"), speeds, Settings.cam_zoom, func(i: int):
		Settings.set_option("cam_zoom", i), false)
	_toggle(v, tr("Inverti la rotazione col tasto destro"), "cam_invert")
	_toggle(v, tr("Sposta la vista col mouse ai bordi dello schermo"), "edge_pan")
	v.add_child(_note(tr("Comandi: WASD o frecce = sposta, Q/E o tasto destro trascinato = ruota, rotellina = zoom, V = vista a colori, U = trasforma in viale la strada selezionata, Esc = smetti di costruire.")))


# ---------------------------------------------------------------- righe
## Riga: nome (e spiegazione piccola sotto) a sinistra, controllo a destra, linea sotto
func _row(v: VBoxContainer, text: String, control: Control, hint := "") -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 44
	row.add_theme_constant_override("separation", 16)
	v.add_child(row)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	left.add_theme_constant_override("separation", 0)
	row.add_child(left)
	left.add_child(Ui.label(text, "StrongLabel"))
	if hint != "":
		left.add_child(Ui.label(hint, "SmallLabel", true))
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(control)
	v.add_child(HSeparator.new())


func _choice(v: VBoxContainer, text: String, items: Array, selected: int, on_pick: Callable, translate := true) -> OptionButton:
	var ob := OptionButton.new()
	for it in items:
		ob.add_item(tr(it) if translate else str(it))
	ob.selected = selected
	ob.custom_minimum_size = Vector2(240, 36)
	ob.item_selected.connect(on_pick)
	_row(v, text, ob)
	return ob


func _toggle(v: VBoxContainer, text: String, key: String, hint := "") -> CheckButton:
	var cb := CheckButton.new()
	cb.button_pressed = bool(Settings.get(key))
	cb.toggled.connect(func(on: bool): Settings.set_option(key, on))
	_row(v, text, cb, hint)
	return cb


func _slider(v: VBoxContainer, text: String, key: String) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var s := HSlider.new()
	s.min_value = 0
	s.max_value = 100
	s.step = 5
	s.value = float(Settings.get(key))
	s.custom_minimum_size = Vector2(200, 24)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(s)
	var val := Ui.label("%d%%" % int(s.value), "StrongLabel")
	val.custom_minimum_size.x = 48
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(val)
	s.value_changed.connect(func(x: float):
		val.text = "%d%%" % int(x)
		Settings.set_option(key, int(x)))
	_row(v, text, h)


## La casella spenta ha la stessa grafica di quella attiva: la si sbiadisce
func _dim(c: Control, off: bool) -> void:
	c.modulate.a = 0.45 if off else 1.0


func _note(text: String) -> Label:
	var l := Ui.label(text, "SmallLabel", true)
	l.custom_minimum_size.x = W - 120
	return l
