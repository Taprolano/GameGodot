extends Control
## Fumetto dell'evento minigioco: compare sopra l'edificio legato al minigioco
## (Game.event), segue la telecamera, mostra il tempo rimasto e si clicca per giocare.

const B = preload("res://scripts/balance.gd")
const CityView = preload("res://scripts/city_view.gd")

signal play(id: String)

var city: CityView
var _panel: PanelContainer
var _icon: TextureRect
var _name: Label
var _time: Label
var _bar: ProgressBar
var _tail: Control
var _id := ""
var _top := Vector3.ZERO     # punto 3D sopra l'edificio (ricalcolato: l'edificio può crescere)
var _t := 0.0
## Margini dai bordi dello schermo (sinistra, alto, destra, basso): barra risorse in alto, barra edifici in basso
const EDGE := Vector4(16, 96, 16, 150)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_panel = PanelContainer.new()
	var st := Ui.box(Ui.PANEL, Ui.R_PANEL, Ui.WARN, 3, 4, Ui.WARN)
	st.shadow_color = Ui.SHADOW
	st.shadow_size = 10
	st.shadow_offset = Vector2(0, 6)
	st.content_margin_left = 12
	st.content_margin_right = 14
	st.content_margin_top = 8
	st.content_margin_bottom = 10
	_panel.add_theme_stylebox_override("panel", st)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_panel.gui_input.connect(_on_gui_input)
	add_child(_panel)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(h)
	_icon = TextureRect.new()
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(_icon)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	_name = Ui.label("", "StrongLabel")
	_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_name)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(row)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(110, 10)
	_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bar.max_value = B.EVENT_DURATION
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_bar)
	_time = Ui.label("", "SmallLabel")
	_time.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_time)
	# punta del fumetto verso l'edificio
	_tail = Control.new()
	_tail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tail.draw.connect(_draw_tail)
	add_child(_tail)
	Game.event_changed.connect(_on_event_changed)
	_on_event_changed()


func _on_event_changed() -> void:
	if Game.event.is_empty():
		_id = ""
		return
	_id = Game.event["id"]
	_icon.texture = Ui.icon(Ui.MINIGAME_ICON.get(_id, "mg_catch"), 40)
	_name.text = tr(B.MINIGAMES[_id]["name"])
	_t = 0.0


func _process(delta: float) -> void:
	var cam := city.camera
	if _id == "" or Game.event.is_empty() or Game.minigame_active or cam == null:
		visible = false
		return
	_top = city.top_of(Game.event["pos"])
	if cam.is_position_behind(_top):
		visible = false
		return
	visible = true
	_t += delta
	var left: float = Game.event["left"]
	_bar.value = left
	_time.text = "%d s" % ceili(left)
	# negli ultimi 10 secondi lampeggia per dire che sta per sparire
	modulate.a = 1.0 if left > 10.0 else 0.55 + 0.45 * absf(sin(_t * 6.0))
	var p := cam.unproject_position(_top)
	var bob := sin(_t * 3.0) * 4.0
	var ps := _panel.get_combined_minimum_size()
	_panel.size = ps
	var want := p - Vector2(ps.x / 2.0, ps.y + 18.0 - bob)
	# se l'edificio è fuori dallo schermo (o sotto i pannelli) il fumetto resta sul bordo
	var vp := get_viewport_rect().size
	var lo := Vector2(EDGE.x, EDGE.y)
	var hi := Vector2(vp.x - EDGE.z - ps.x, vp.y - EDGE.w - ps.y)
	var clamped := Vector2(clampf(want.x, lo.x, maxf(lo.x, hi.x)), clampf(want.y, lo.y, maxf(lo.y, hi.y)))
	_panel.position = clamped
	_tail.visible = clamped.is_equal_approx(want)
	_tail.position = p + Vector2(-12, -21 + bob)
	_tail.size = Vector2(24, 18)
	_tail.queue_redraw()


func _draw_tail() -> void:
	var pts := PackedVector2Array([Vector2(0, 0), Vector2(24, 0), Vector2(12, 16)])
	_tail.draw_colored_polygon(pts, Ui.WARN)
	_tail.draw_colored_polygon(PackedVector2Array([Vector2(5, 0), Vector2(19, 0), Vector2(12, 9)]), Ui.PANEL)


func _on_gui_input(event: InputEvent) -> void:
	var clicked := false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		clicked = mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
	elif event is InputEventScreenTouch:
		clicked = (event as InputEventScreenTouch).pressed
	if clicked:
		accept_event()
		var id := Game.start_event()
		if id != "":
			play.emit(id)
