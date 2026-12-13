class_name MilestonesPopup
extends Modal
## Hitos de los generadores: con cada hito (25, 50, 100… unidades) un generador produce el doble.
## Aquí se ven todos: los alcanzados, el siguiente y cuánto falta. Se abre desde el inventario
## y desde la pestaña Logros.


func _init() -> void:
	scrollable = true


## [alcanzados, total] entre los generadores ya descubiertos.
static func totals() -> Array:
	var got := 0
	var total := 0
	for g in _shown():
		total += Game.milestones.size()
		for ms in Game.milestones:
			got += int(g.owned >= int(ms.owned))
	return [got, total]


## Los generadores que el jugador ya conoce (tiene alguno o es el siguiente por comprar).
static func _shown() -> Array:
	var list := []
	for g in Game.generators:
		list.append(g)
		if g.owned == 0:
			break
	return list


func _build() -> void:
	var text := Themes.color("text")
	var dim := text.darkened(0.3)
	var accent := Themes.color("accent")
	add_label(38, text, tr("Hitos"))
	var t := totals()
	add_label(20, dim, tr("Al llegar a cierto número de unidades, un generador multiplica su producción. Llevas %d de %d.") % t)
	var steps := PackedStringArray()
	for ms in Game.milestones:
		steps.append("%d" % int(ms.owned))
	add_label(18, dim.darkened(0.15), tr("Hitos: %s") % ", ".join(steps))
	var cap := Game.generator_cap()
	if cap > 0:
		var cap_text := tr("Tope de esta mina: %d por generador.") % cap
		if cap < Game.generator_cap_max():
			cap_text += " " + tr("Sube con cada vuelta a la superficie (+%d) y cada Hundido liberado (+%d), hasta %d.") % [
				int(Game.cap_rules.get("per_prestige", 0)), int(Game.cap_rules.get("per_sunken", 0)), Game.generator_cap_max()]
		add_label(19, accent, cap_text)

	for g in _shown():
		var card := PanelContainer.new()
		card.mouse_filter = Control.MOUSE_FILTER_PASS
		var box := Styles.box(Themes.color("panel").lightened(0.06), Themes.color("panel").lightened(0.2), 16, 2)
		box.content_margin_left = 18
		box.content_margin_right = 18
		box.content_margin_top = 10
		box.content_margin_bottom = 12
		card.add_theme_stylebox_override("panel", box)
		content.add_child(card)
		var v := VBoxContainer.new()
		v.mouse_filter = Control.MOUSE_FILTER_PASS
		v.add_theme_constant_override("separation", 6)
		card.add_child(v)
		var got := 0
		for ms in Game.milestones:
			got += int(g.owned >= int(ms.owned))
		_line(v, 24, text, tr("%s  ·  tienes %d") % [g.name, g.owned])
		var next := Game.next_milestone(g)
		var status: String
		if cap > 0 and not next.is_empty() and int(next.owned) > cap:
			status = tr("%d/%d hitos  ·  x%s  ·  el siguiente (%d) pide subir el tope") % [got, Game.milestones.size(),
				NumberFormat.format_rate(Game.milestone_multiplier(g.owned)), int(next.owned)]
		elif next.is_empty():
			status = tr("Todos los hitos  ·  producción x%s") % NumberFormat.format_rate(Game.milestone_multiplier(g.owned))
		else:
			status = tr("%d/%d hitos  ·  x%s  ·  siguiente: %d (x%s)") % [got, Game.milestones.size(),
				NumberFormat.format_rate(Game.milestone_multiplier(g.owned)), int(next.owned), NumberFormat.format_rate(float(next.mult))]
		_line(v, 19, accent if got > 0 else dim, status)
		var bar := HBoxContainer.new()  # una casilla por hito
		bar.mouse_filter = Control.MOUSE_FILTER_PASS
		bar.add_theme_constant_override("separation", 6)
		v.add_child(bar)
		for ms in Game.milestones:
			var cell := ColorRect.new()
			cell.mouse_filter = Control.MOUSE_FILTER_PASS
			cell.custom_minimum_size = Vector2(0, 10)
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cell.color = accent if g.owned >= int(ms.owned) else Themes.color("panel").darkened(0.3)
			if cap > 0 and int(ms.owned) > cap:  # tras el tope: aún fuera de alcance en esta mina
				cell.color = Themes.color("panel").darkened(0.55)
				cell.custom_minimum_size.y = 4
			bar.add_child(cell)

	SafeTap.connect_tap(add_button(tr("Cerrar"), accent, Themes.color("background")), close)


func _line(parent: Control, size: int, color: Color, s: String) -> void:
	var l := add_label(size, color, s)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	content.remove_child(l)
	parent.add_child(l)
