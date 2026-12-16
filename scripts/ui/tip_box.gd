extends HBoxContainer
## Riga (HBox) con un suggerimento a righe con icone (Ui.rules_box) invece del testo semplice.
## Si usa set_tip(titolo, righe); le righe sono [icona, testo, tono].

var tip_title := ""
var tip_rows: Array = []


func set_tip(title: String, rows: Array) -> void:
	tip_title = title
	tip_rows = rows
	tooltip_text = Ui.rules_text(title, rows)


func _make_custom_tooltip(_for_text: String) -> Object:
	if tip_rows.is_empty():
		return null
	return Ui.rules_box(tip_title, tip_rows, 340)
