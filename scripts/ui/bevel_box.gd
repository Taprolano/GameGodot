@tool
extends StyleBox
## Riquadro "in rilievo" stile programmi anni '90: bordo chiaro in alto e a sinistra,
## scuro in basso e a destra (al contrario quando è "incassato", per pulsanti premuti e campi).
## Angoli vivi, nessuna ombra morbida.

@export var bg := Color("#C0C0C0")
@export var light := Color("#FFFFFF")
@export var dark := Color("#808080")
@export var outline := Color("#1A1A1A")   # trasparente = senza contorno esterno
@export var outline_w := 1
@export var width := 2                     # spessore del rilievo
@export var sunken := false


func _draw(ci: RID, rect: Rect2) -> void:
	var r := rect
	if outline.a > 0.0 and outline_w > 0:
		RenderingServer.canvas_item_add_rect(ci, r, outline)
		r = r.grow(-outline_w)
	var tl := dark if sunken else light
	var br := light if sunken else dark
	if width > 0:
		RenderingServer.canvas_item_add_rect(ci, r, br)
		RenderingServer.canvas_item_add_rect(ci, Rect2(r.position, r.size - Vector2(width, width)), tl)
		r = r.grow(-width)
	if bg.a > 0.0:
		RenderingServer.canvas_item_add_rect(ci, r, bg)
