extends Node
## Autoload "Settings": opzioni del giocatore (lingua, schermo intero, qualità grafica),
## salvate in user://settings.cfg, separate dalla partita.
## Le lingue: il testo nel codice è in italiano dentro tr("..."); l'inglese è in lang_en.gd.

const LangEN = preload("res://scripts/lang_en.gd")
const PATH := "user://settings.cfg"
const LANGUAGES := {"it": "Italiano", "en": "English"}
const QUALITY_NAMES := ["Bassa", "Media", "Alta"]

var language := ""
var fullscreen := false
var quality := 2          # 0 bassa, 1 media, 2 alta
var ui := {}              # preferenze dell'interfaccia: pannelli chiusi, "non mostrare più"...


func _ready() -> void:
	var t := Translation.new()
	t.locale = "en"
	for k in LangEN.EN:
		t.add_message(k, LangEN.EN[k])
	TranslationServer.add_translation(t)

	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		language = str(cfg.get_value("game", "language", ""))
		fullscreen = bool(cfg.get_value("video", "fullscreen", false))
		quality = clampi(int(cfg.get_value("video", "quality", 2)), 0, 2)
		for k in cfg.get_section_keys("ui") if cfg.has_section("ui") else []:
			ui[k] = cfg.get_value("ui", k)
	if not LANGUAGES.has(language):
		# primo avvio: la lingua del sistema se è l'italiano, altrimenti l'inglese
		language = "it" if OS.get_locale_language() == "it" else "en"
	apply()


func apply() -> void:
	TranslationServer.set_locale(language)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	get_viewport().msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][quality]


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("game", "language", language)
	cfg.set_value("video", "fullscreen", fullscreen)
	cfg.set_value("video", "quality", quality)
	for k in ui:
		cfg.set_value("ui", k, ui[k])
	cfg.save(PATH)


## Preferenza dell'interfaccia (salvata subito)
func get_ui(key: String, default: Variant = false) -> Variant:
	return ui.get(key, default)


func set_ui(key: String, value: Variant) -> void:
	ui[key] = value
	save()


## Qualità grafica sulla scena 3D: bassa = niente ombre, alta = anche l'ombreggiatura negli angoli (SSAO)
func apply_3d(env: Environment, sun: DirectionalLight3D) -> void:
	sun.shadow_enabled = quality >= 1
	env.ssao_enabled = quality >= 2
