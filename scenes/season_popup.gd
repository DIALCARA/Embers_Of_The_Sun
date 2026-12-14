class_name SeasonPopup
extends Modal
## Pase de temporada: 10 niveles con recompensa gratis y premium. Se renueva cada mes.


func _init() -> void:
	scrollable = true


func _build() -> void:
	if not Shop.changed.is_connected(rebuild):
		Shop.changed.connect(rebuild)
	var text := Themes.color("text")
	var accent := Themes.color("accent")
	var xp := int(Shop.season.get("xp", 0))
	var tier := Shop.season_tier()
	var premium: bool = Shop.season.get("premium", false)

	add_label(40, text, tr("Pase de temporada"))
	add_label(22, text.darkened(0.3), tr("Temporada %s  ·  termina en %s") % [
		Shop.season_id(), NumberFormat.format_duration(_season_end() - Shop.now())])
	add_label(28, accent, tr("Nivel %d / %d") % [tier, Shop.SEASON_TIERS])

	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 16)
	bar.max_value = 1.0
	bar.value = 1.0 if tier >= Shop.SEASON_TIERS else float(xp % Shop.SEASON_XP_PER_TIER) / Shop.SEASON_XP_PER_TIER
	bar.add_theme_stylebox_override("background", Styles.box(Themes.color("background"), Color.TRANSPARENT, 8))
	bar.add_theme_stylebox_override("fill", Styles.box(accent, Color.TRANSPARENT, 8))
	content.add_child(bar)
	add_label(19, text.darkened(0.4), tr("XP: +%d por minuto jugando, +%d por logro, +%d por prestige") % [
		Shop.XP_PER_MINUTE, Shop.XP_PER_ACHIEVEMENT, Shop.XP_PER_PRESTIGE])

	if not premium:
		var buy := add_button(tr("Pase premium  ·  %s") % Shop.price("season_pass"), accent, Themes.color("background"))
		buy.disabled = not Shop.can_buy("season_pass")
		SafeTap.connect_tap(buy, func(): Shop.purchase("season_pass"))

	for t in range(1, Shop.SEASON_TIERS + 1):
		_tier_row(t, tier)

	SafeTap.connect_tap(add_button(tr("Volver a la tienda"), Themes.color("panel").lightened(0.12), text),
		func(): switch_to.emit(StorePopup.new()))


func _tier_row(t: int, current_tier: int) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	content.add_child(row)
	var label := Label.new()
	label.text = str(t)
	label.custom_minimum_size = Vector2(44, 0)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 26)
	label.add_theme_color_override("font_color",
		Themes.color("accent") if t <= current_tier else Themes.color("text").darkened(0.5))
	row.add_child(label)
	row.add_child(_reward_button(t, false))
	row.add_child(_reward_button(t, true))


func _reward_button(t: int, premium: bool) -> Button:
	var reward := Shop.season_reward(t, premium)
	var claimed: bool = Shop.season.get("paid" if premium else "free", []).has(t)
	var what := tr("%d gemas") % reward.get("gems", 0)
	if reward.has("skin"):
		what += tr(" + aspecto %s") % tr(Shop.SKINS[reward.skin].name)
	var b := Button.new()
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, 68)
	b.focus_mode = Control.FOCUS_NONE
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_font_size_override("font_size", 19)
	b.text = (tr("Premium: ") if premium else tr("Gratis: ")) + (tr("cobrado") if claimed else what)
	b.disabled = not Shop.can_claim(t, premium)
	var fill := Themes.color("accent") if premium else Themes.color("panel").lightened(0.15)
	var off := Themes.color("panel").darkened(0.25)
	b.add_theme_stylebox_override("normal", Styles.box(fill, fill, 14))
	b.add_theme_stylebox_override("hover", Styles.box(fill.lightened(0.08), fill, 14))
	b.add_theme_stylebox_override("pressed", Styles.box(fill.darkened(0.15), fill, 14))
	b.add_theme_stylebox_override("disabled", Styles.box(off, off, 14))
	var font := Themes.color("background") if premium else Themes.color("text")
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(state, font)
	b.add_theme_color_override("font_disabled_color", Themes.color("text").darkened(0.45))
	SafeTap.connect_tap(b, func():
		if Shop.claim(t, premium):
			Feedback.collect())
	return b


## Inicio del mes siguiente (fin de la temporada actual).
func _season_end() -> float:
	var d := Time.get_datetime_dict_from_unix_time(int(Shop.now()))
	var year: int = d.year + (1 if d.month == 12 else 0)
	var month: int = 1 if d.month == 12 else d.month + 1
	return Time.get_unix_time_from_datetime_dict({"year": year, "month": month, "day": 1, "hour": 0, "minute": 0, "second": 0})
