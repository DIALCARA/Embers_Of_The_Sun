class_name JuntaLetterPopup
extends Modal
## Carta de la Junta de la Orden (docs/lore.md → La Orden: una por planeta). Llega sola a la mina.

var text := ""


static func create(letter: String) -> JuntaLetterPopup:
	var p := JuntaLetterPopup.new()
	p.text = letter
	return p


func _build() -> void:
	var ink := Color("3a2414")
	add_label(36, Themes.color("text"), tr("Carta de la Junta"))
	var paper := PanelContainer.new()
	paper.mouse_filter = Control.MOUSE_FILTER_PASS
	var box := Styles.box(Color("e8dcc0"), Color("a8916a"), 8, 3)
	for side in ["left", "right"]:
		box.set("content_margin_" + side, 28)
	for side in ["top", "bottom"]:
		box.set("content_margin_" + side, 22)
	paper.add_theme_stylebox_override("panel", box)
	content.add_child(paper)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_PASS
	v.add_theme_constant_override("separation", 14)
	paper.add_child(v)
	for pair in [[22, ink, text, HORIZONTAL_ALIGNMENT_LEFT],
			[20, ink.lightened(0.2), tr("— La Junta de la Orden de los Excavadores"), HORIZONTAL_ALIGNMENT_RIGHT]]:
		var l := add_label(pair[0], pair[1], pair[2])
		l.horizontal_alignment = pair[3]
		content.remove_child(l)
		v.add_child(l)
	add_label(19, Themes.color("text").darkened(0.25), tr("Ferra: «Herramientas sí. Que no te digan qué buscar.»"))
	SafeTap.connect_tap(add_button(tr("Guardar la carta"), Themes.color("accent"), Themes.color("background")), close)
