class_name MissionsPopup
extends Modal
## Misiones (diarias / semanales / mensuales) y bono de conexión, en pestañas.
## Las reglas y los premios están en core/missions.gd.

const TABS := [["daily", "Diarias"], ["weekly", "Semanales"], ["monthly", "Mensuales"], ["login", "Conexión"]]

var tab := "daily"


func _init(start_tab := "") -> void:
	scrollable = true
	if start_tab != "":
		tab = start_tab


func _build() -> void:
	var text := Themes.color("text")
	add_label(40, text, tr("Misiones"))
	_tabs()
	if tab == "login":
		_login()
	else:
		_period(tab)
	SafeTap.connect_tap(add_button(tr("Cerrar"), Themes.color("panel").lightened(0.12), text), close)


func _tabs() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	content.add_child(row)
	for pair in TABS:
		var id: String = pair[0]
		var on := id == tab
		var b := _button(tr(pair[1]) + _badge(id), on, true)
		b.custom_minimum_size = Vector2(0, 60)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 19)
		SafeTap.connect_tap(b, func():
			tab = id
			rebuild())
		row.add_child(b)


## " •" si en esa pestaña hay algo por cobrar.
func _badge(id: String) -> String:
	if id == "login":
		return " •" if Missions.can_claim_login() else ""
	var pending := Missions.can_claim_chest(id) or Missions.missions(id).any(
		func(m): return Missions.is_done(m) and not m.claimed)
	return " •" if pending else ""


# --- Misiones ---------------------------------------------------------------------------

func _period(period: String) -> void:
	var dim := Themes.color("text").darkened(0.35)
	add_label(19, dim, tr("Se renuevan en %s") % NumberFormat.format_duration(Missions.resets_in(period)))
	var list := Missions.missions(period)
	for i in list.size():
		_mission_row(period, i, list[i])
	_chest_row(period, list)
	if period != "monthly":
		var free := Missions.free_rerolls_left()
		var note := tr("Cambios gratis hoy: %d") % free if free > 0 else tr("Puedes cambiar una misión viendo un vídeo")
		add_label(17, dim, note)


func _mission_row(period: String, i: int, m: Dictionary) -> void:
	var r := Missions.reward(period)
	var done := Missions.is_done(m)
	var progress := "%s / %s" % [NumberFormat.format(m.progress), NumberFormat.format(m.target)]
	if m.kind == "depth":
		progress += " m"
	var gold: float = r.gold * Shop.reward_free_mult()
	var reward := "+%s %s  ·  %s  ·  +%d XP" % [NumberFormat.format(gold), I18n.lower(_currency()), tr("+%d gemas") % r.gems, r.xp]
	var row := _row(_title(m), progress if not m.claimed else tr("Cobrado"), reward, m.claimed,
		-1.0 if m.claimed else m.progress / maxf(m.target, 1.0))
	if m.claimed:
		return
	if done:
		var video := Shop.reward_video_mult()
		if video > Shop.reward_free_mult():
			var b := _button(tr("x%s (vídeo)") % NumberFormat.format_rate(video), true, false)
			SafeTap.connect_tap(b, func():
				Missions.claim_with_video(period, i)
				rebuild())
			row.add_child(b)
		var c := _button(tr("Cobrar"), true, false)
		SafeTap.connect_tap(c, func():
			if Missions.claim(period, i):
				Feedback.collect()
			rebuild())
		row.add_child(c)
	elif Missions.can_reroll(period, i):
		var free := Missions.free_rerolls_left() > 0
		if free or Shop.available():
			var b := _button(tr("Cambiar") if free else tr("Cambiar (vídeo)"), false, false)
			SafeTap.connect_tap(b, func():
				Missions.reroll(period, i, not free)
				rebuild())
			row.add_child(b)


func _chest_row(period: String, list: Array) -> void:
	var c := Missions.chest_reward(period)
	var claimed: int = list.filter(func(m): return m.claimed).size()
	var what: String = tr("+%d gemas") % c.gems
	if c.item != "":
		what += "  ·  " + Workshop.item_name(c.item)
	var opened: bool = Missions.state[period].chest
	var status := tr("Abierto") if opened else tr("Cobra todas: %d / %d") % [claimed, list.size()]
	var row := _row(tr("Cofre de recompensa"), status, what, opened,
		-1.0 if opened else float(claimed) / maxf(list.size(), 1.0))
	if Missions.can_claim_chest(period):
		var b := _button(tr("Abrir"), true, false)
		SafeTap.connect_tap(b, func():
			if Missions.claim_chest(period):
				Feedback.collect()
			rebuild())
		row.add_child(b)


func _title(m: Dictionary) -> String:
	match m.kind:
		"tap": return tr("Toca la mina")
		"buy_gen": return tr("Compra generadores")
		"buy_upg": return tr("Compra mejoras")
		"earn": return tr("Gana %s") % I18n.lower(_currency())
		"finds": return tr("Abre cofres perdidos")
		"expedition": return tr("Juega expediciones")
		"depth": return tr("Llega hondo en una expedición")
		"achievement": return tr("Desbloquea logros")
		"prestige": return Themes.current.get("prestige", {}).get("action", tr("Reiniciar"))
		"login_days": return tr("Juega en días distintos")
	return m.kind


func _currency() -> String:
	return Themes.current.get("currency", {}).get("name", "")


# --- Bono de conexión ----------------------------------------------------------------------

func _login() -> void:
	var s := Missions.login_state()
	var dim := Themes.color("text").darkened(0.35)
	var m := Missions.login_mult()
	var note := tr("Entra cada día: los premios suben día a día. Si faltas, no pierdes la racha.")
	if m > 1.0:
		note += "  " + tr("Semana %d: premios x%s") % [int(s.cycle) + 1, NumberFormat.format_rate(m)]
	add_label(19, dim, note)
	var today_free := Missions.can_claim_login()
	for i in Missions.LOGIN.size():
		var is_today: bool = i == int(s.next) and today_free
		var claimed: bool = i < int(s.next)
		var status := tr("Cobrado") if claimed else (tr("Hoy") if is_today else "")
		var row := _row(tr("Día %d") % (i + 1), status, _login_text(Missions.login_reward(i)), claimed)
		if is_today:
			var b := _button(tr("Cobrar"), true, false)
			SafeTap.connect_tap(b, func():
				if not Missions.claim_login().is_empty():
					Feedback.collect()
					Notify.maybe_ask()  # buen momento para pedir permiso de avisos: "vuelve mañana"
				rebuild())
			row.add_child(b)
	if not today_free:
		add_label(18, dim, tr("Vuelve mañana para el siguiente premio"))


func _login_text(r: Dictionary) -> String:
	var parts := []
	if r.has("gold"):
		parts.append("+%s %s" % [NumberFormat.format(r.gold), I18n.lower(_currency())])
	if r.has("gems"):
		parts.append(tr("+%d gemas") % r.gems)
	if r.has("boost_hours"):
		parts.append(tr("Producción x2 durante %s") % NumberFormat.format_duration(r.boost_hours * 3600.0))
	if r.has("item"):
		parts.append(Workshop.item_name(r.item))
	return "  ·  ".join(parts)


# --- Piezas ----------------------------------------------------------------------------------

## Fila: título, barra de progreso (ratio >= 0) con su texto, y premio; los botones van apilados a la derecha.
func _row(title: String, status: String, reward: String, faded: bool, ratio := -1.0) -> VBoxContainer:
	var text := Themes.color("text")
	var accent := Themes.color("accent")
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.add_theme_stylebox_override("panel", Styles.box(Themes.color("panel").lightened(0.05), Color.TRANSPARENT, 16, 0, 14))
	if faded:
		panel.modulate.a = 0.55
	content.add_child(panel)
	var hbox := HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 10)
	panel.add_child(hbox)
	var texts := VBoxContainer.new()
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", 4)
	hbox.add_child(texts)
	texts.add_child(_label(title, 24, text))
	if ratio >= 0.0 or status != "":
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		texts.add_child(line)
		if ratio >= 0.0:
			var bar := Control.new()
			bar.custom_minimum_size = Vector2(0, 14)
			bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			bar.draw.connect(func():
				bar.draw_rect(Rect2(Vector2.ZERO, bar.size), Themes.color("panel").darkened(0.35))
				bar.draw_rect(Rect2(Vector2.ZERO, Vector2(bar.size.x * clampf(ratio, 0.0, 1.0), bar.size.y)), accent))
			line.add_child(bar)
		var st := _label(status, 20, accent)
		st.autowrap_mode = TextServer.AUTOWRAP_OFF
		line.add_child(st)
	if reward != "":
		texts.add_child(_label(reward, 18, text.darkened(0.3)))
	var buttons := VBoxContainer.new()
	buttons.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	buttons.add_theme_constant_override("separation", 8)
	hbox.add_child(buttons)
	return buttons


func _label(t: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _button(label: String, primary: bool, wide: bool) -> Button:
	var accent := Themes.color("accent")
	var fill := accent if primary else Themes.color("panel").lightened(0.15)
	var b := Button.new()
	b.text = label
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not wide:
		b.custom_minimum_size = Vector2(150, 56)
	b.add_theme_font_size_override("font_size", 19)
	b.add_theme_stylebox_override("normal", Styles.box(fill, fill, 14))
	b.add_theme_stylebox_override("hover", Styles.box(fill.lightened(0.08), fill, 14))
	b.add_theme_stylebox_override("pressed", Styles.box(fill.darkened(0.15), fill, 14))
	var font := Themes.color("background") if primary else Themes.color("text")
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(state, font)
	return b
