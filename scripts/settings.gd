extends Node
## Autoload "Settings": opzioni del giocatore, salvate in user://settings.cfg, separate dalla partita.
## Video (modalità schermo, risoluzione, VSync, limite FPS, qualità), interfaccia (dimensione,
## formato numeri), telecamera, città (abitanti, auto, fumetti dei minigiochi), tutorial e audio.
## Le lingue: il testo nel codice è in italiano dentro tr("..."); l'inglese è in lang_en.gd.
## Il pannello che le mostra è scripts/ui/options_panel.gd (menu principale e partita).

signal changed                 # un'opzione è cambiata: chi disegna il mondo 3D la riapplica

const LangEN = preload("res://scripts/lang_en.gd")
const PATH := "user://settings.cfg"
const LANGUAGES := {"it": "Italiano", "en": "English"}

const WINDOW_NAMES := ["Finestra", "Schermo intero", "Finestra senza bordi"]
const RESOLUTIONS := [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)]
const FPS_LIMITS := [0, 30, 60, 120, 144]          # 0 = illimitato
const QUALITY_NAMES := ["Bassa", "Media", "Alta", "Personalizzata"]
const QUALITY_CUSTOM := 3
const AA_NAMES := ["No", "2x", "4x"]
const UI_SCALES := [0.8, 0.9, 1.0, 1.1, 1.2, 1.3, 1.4, 1.5]
const NUMBER_NAMES := ["Abbreviato (1.25M)", "Scientifico (1.25e6)"]
const CAM_SPEEDS := [0.5, 0.75, 1.0, 1.5, 2.0]     # moltiplicatori della telecamera
const BUS_MUSIC := "Music"
const BUS_SFX := "SFX"

## Valori predefiniti (anche per "Ripristina predefinite"). La lingua non si ripristina.
const DEFAULTS := {
	"window_mode": 0, "resolution": 1, "vsync": true, "fps_limit": 0,
	"quality": 2, "shadows": true, "ssao": true, "antialias": 2,
	"ui_scale": 2, "number_format": 0,
	"cam_rotate": 2, "cam_pan": 2, "cam_zoom": 2, "cam_invert": false, "edge_pan": false,
	"show_walkers": true, "show_cars": true, "show_events": true, "tutorial": true,
	"vol_master": 80, "vol_music": 80, "vol_sfx": 80, "mute_unfocused": true,
}

var language := ""
var window_mode := 0           # indice in WINDOW_NAMES
var resolution := 1            # indice in RESOLUTIONS (vale in finestra)
var vsync := true
var fps_limit := 0             # indice in FPS_LIMITS
var quality := 2               # 0 bassa, 1 media, 2 alta, 3 personalizzata
var shadows := true            # usati solo con qualità personalizzata
var ssao := true
var antialias := 2             # indice in AA_NAMES
var ui_scale := 2              # indice in UI_SCALES
var number_format := 0         # 0 abbreviato, 1 scientifico
var cam_rotate := 2            # indici in CAM_SPEEDS
var cam_pan := 2
var cam_zoom := 2
var cam_invert := false        # inverte la rotazione col tasto destro trascinato
var edge_pan := false          # sposta la vista col mouse ai bordi dello schermo
var show_walkers := true
var show_cars := true
var show_events := true        # fumetti dei minigiochi in città
var tutorial := true           # false = le partite nuove partono senza tutorial
var vol_master := 80           # 0-100
var vol_music := 80
var vol_sfx := 80
var mute_unfocused := true
var ui := {}                   # preferenze dell'interfaccia: pannelli chiusi, "non mostrare più"...

var _focused := true


func _ready() -> void:
	var t := Translation.new()
	t.locale = "en"
	for k in LangEN.EN:
		t.add_message(k, LangEN.EN[k])
	TranslationServer.add_translation(t)
	_make_buses()

	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		language = str(cfg.get_value("game", "language", ""))
		for k in DEFAULTS:
			set(k, type_convert(cfg.get_value("options", k, DEFAULTS[k]), typeof(DEFAULTS[k])))
		# salvataggi vecchi: "fullscreen" e "quality" erano nella sezione video
		if not cfg.has_section_key("options", "window_mode") and bool(cfg.get_value("video", "fullscreen", false)):
			window_mode = 1
		if not cfg.has_section_key("options", "quality") and cfg.has_section_key("video", "quality"):
			quality = int(cfg.get_value("video", "quality", 2))
		for k in cfg.get_section_keys("ui") if cfg.has_section("ui") else []:
			ui[k] = cfg.get_value("ui", k)
	_clamp_all()
	if not LANGUAGES.has(language):
		# primo avvio: la lingua del sistema se è l'italiano, altrimenti l'inglese
		language = "it" if OS.get_locale_language() == "it" else "en"
	apply()


func _clamp_all() -> void:
	window_mode = clampi(window_mode, 0, WINDOW_NAMES.size() - 1)
	resolution = clampi(resolution, 0, RESOLUTIONS.size() - 1)
	fps_limit = clampi(fps_limit, 0, FPS_LIMITS.size() - 1)
	quality = clampi(quality, 0, QUALITY_NAMES.size() - 1)
	antialias = clampi(antialias, 0, AA_NAMES.size() - 1)
	ui_scale = clampi(ui_scale, 0, UI_SCALES.size() - 1)
	number_format = clampi(number_format, 0, NUMBER_NAMES.size() - 1)
	cam_rotate = clampi(cam_rotate, 0, CAM_SPEEDS.size() - 1)
	cam_pan = clampi(cam_pan, 0, CAM_SPEEDS.size() - 1)
	cam_zoom = clampi(cam_zoom, 0, CAM_SPEEDS.size() - 1)
	vol_master = clampi(vol_master, 0, 100)
	vol_music = clampi(vol_music, 0, 100)
	vol_sfx = clampi(vol_sfx, 0, 100)


## Applica tutto quello che non dipende dalla scena 3D (lingua, finestra, FPS, interfaccia, audio)
func apply(window := true) -> void:
	TranslationServer.set_locale(language)
	if window:
		_apply_window()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = FPS_LIMITS[fps_limit]
	get_viewport().msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][aa_level()]
	get_tree().root.content_scale_factor = UI_SCALES[ui_scale]
	apply_audio()
	changed.emit()


func _apply_window() -> void:
	# nel gioco esportato su un telefono non c'è una finestra da cambiare
	if OS.has_feature("mobile"):
		return
	match window_mode:
		1:
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		2:
			# finestra senza bordi grande quanto lo schermo
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
			var scr := DisplayServer.window_get_current_screen()
			DisplayServer.window_set_position(DisplayServer.screen_get_position(scr))
			DisplayServer.window_set_size(DisplayServer.screen_get_size(scr))
		_:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			# la finestra non può essere più grande dello schermo
			var want: Vector2i = RESOLUTIONS[resolution]
			var scr := DisplayServer.window_get_current_screen()
			var area := DisplayServer.screen_get_usable_rect(scr)
			var sz := Vector2i(mini(want.x, area.size.x), mini(want.y, area.size.y))
			DisplayServer.window_set_size(sz)
			DisplayServer.window_set_position(area.position + (area.size - sz) / 2)


# ---------------------------------------------------------------- qualità
func shadows_on() -> bool:
	return shadows if quality == QUALITY_CUSTOM else quality >= 1


func ssao_on() -> bool:
	return ssao if quality == QUALITY_CUSTOM else quality >= 2


func aa_level() -> int:
	return antialias if quality == QUALITY_CUSTOM else quality


## Qualità grafica sulla scena 3D: bassa = niente ombre, alta = anche l'ombreggiatura negli angoli (SSAO)
func apply_3d(env: Environment, sun: DirectionalLight3D) -> void:
	sun.shadow_enabled = shadows_on()
	env.ssao_enabled = ssao_on()


## Passando da un livello pronto a "Personalizzata" si parte dai valori di quel livello
func set_quality(q: int) -> void:
	if q == QUALITY_CUSTOM and quality != QUALITY_CUSTOM:
		shadows = shadows_on()
		ssao = ssao_on()
		antialias = aa_level()
	quality = q


# ---------------------------------------------------------------- audio
## Il gioco per ora non ha suoni: i bus "Music" e "SFX" sono pronti per quando arriveranno
## (un AudioStreamPlayer con bus = "Music" o "SFX" segue da solo il suo volume).
func _make_buses() -> void:
	for b in [BUS_MUSIC, BUS_SFX]:
		if AudioServer.get_bus_index(b) == -1:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, "Master")


func apply_audio() -> void:
	var muted := mute_unfocused and not _focused
	_set_bus("Master", vol_master, muted)
	_set_bus(BUS_MUSIC, vol_music, false)
	_set_bus(BUS_SFX, vol_sfx, false)


func _set_bus(bus: String, vol: int, muted: bool) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i == -1:
		return
	AudioServer.set_bus_volume_db(i, linear_to_db(vol / 100.0))
	AudioServer.set_bus_mute(i, muted or vol == 0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_focused = false
		apply_audio()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focused = true
		apply_audio()


# ---------------------------------------------------------------- salvataggio
func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("game", "language", language)
	for k in DEFAULTS:
		cfg.set_value("options", k, get(k))
	for k in ui:
		cfg.set_value("ui", k, ui[k])
	cfg.save(PATH)


## Cambia un'opzione, la applica e la salva
func set_option(key: String, value: Variant) -> void:
	set(key, value)
	_clamp_all()
	apply(key in ["window_mode", "resolution"])   # la finestra si tocca solo se cambia lei
	save()


## Rimette i valori predefiniti (non la lingua né le preferenze dei pannelli)
func reset_defaults() -> void:
	for k in DEFAULTS:
		set(k, DEFAULTS[k])
	apply()
	save()


## Preferenza dell'interfaccia (salvata subito)
func get_ui(key: String, default: Variant = false) -> Variant:
	return ui.get(key, default)


func set_ui(key: String, value: Variant) -> void:
	ui[key] = value
	save()
