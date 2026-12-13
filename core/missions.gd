extends Node
## Misiones diarias, semanales y mensuales + bono de conexión (7 días que van subiendo).
## Es de la cuenta (no de una partida): <save_dir>/missions.json. Diseño: docs/monetizacion.md.
##
##   - Cada periodo (día / semana que empieza el lunes / mes, en hora local) trae misiones nuevas.
##   - El progreso se cuenta con las señales del juego (compras, prestige, cofres, expediciones...)
##     y, para toques y oro, mirando cuánto subieron los contadores de Game.
##   - Premio de cada misión: oro (según tu producción al cobrar) + gemas + XP del pase.
##     El oro sigue el nivel de cuenta como el resto de premios (x1/x2/x4, o mejor con vídeo).
##     VIP: gemas x2. Completar todas las del periodo abre un cofre (semanal/mensual: objeto del taller).
##   - Cambiar una misión: con vídeo siempre; gratis 1 al día con Sin anuncios VIP y 3 con VIP.

signal changed

const FILE := "missions.json"
const DAY := 86400.0
const PERIODS := ["daily", "weekly", "monthly"]
## Plantillas: kind, target fijo o 'seconds' (oro = producción x segundos), 'min' para el oro.
const POOLS := {
	"daily": [
		{"kind": "tap", "target": 300}, {"kind": "buy_gen", "target": 25}, {"kind": "buy_upg", "target": 2},
		{"kind": "earn", "seconds": 1800, "min": 2000}, {"kind": "finds", "target": 2},
		{"kind": "expedition", "target": 2},
	],
	"weekly": [
		{"kind": "tap", "target": 3000}, {"kind": "buy_gen", "target": 200}, {"kind": "buy_upg", "target": 10},
		{"kind": "earn", "seconds": 6 * 3600, "min": 50000}, {"kind": "finds", "target": 12},
		{"kind": "expedition", "target": 7}, {"kind": "depth", "target": 160}, {"kind": "achievement", "target": 3},
		{"kind": "prestige", "target": 1},
	],
	"monthly": [
		{"kind": "tap", "target": 15000}, {"kind": "buy_gen", "target": 1000},
		{"kind": "earn", "seconds": 48 * 3600, "min": 1000000}, {"kind": "finds", "target": 50},
		{"kind": "expedition", "target": 25}, {"kind": "achievement", "target": 8},
		{"kind": "prestige", "target": 3}, {"kind": "login_days", "target": 20},
	],
}
const COUNT := {"daily": 3, "weekly": 5, "monthly": 5}
## Premio por misión: segundos de producción en oro, gemas y XP del pase de temporada.
const REWARD := {
	"daily": {"gold_seconds": 600, "gems": 5, "xp": 15},
	"weekly": {"gold_seconds": 1800, "gems": 15, "xp": 40},
	"monthly": {"gold_seconds": 3 * 3600, "gems": 40, "xp": 100},
}
## Cofre al cobrar todas las del periodo.
const CHEST := {
	"daily": {"gems": 10},
	"weekly": {"gems": 60, "item": "caja_piezas"},
	"monthly": {"gems": 200, "item": "plano_dorado", "premium_gems": 100},
}
const FREE_REROLLS := {2: 1, 3: 3}  # Shop.Tier: NO_ADS_VIP, VIP
const VIP_GEMS_MULT := 2
## Bono de conexión: día -> premio. Cada semana completada multiplica (x1, x1.5, x2... hasta x3).
const LOGIN := [
	{"gold_seconds": 900}, {"gems": 10}, {"gold_seconds": 2700}, {"gems": 20},
	{"boost_hours": 2}, {"gems": 35}, {"gems": 50, "item": "engranaje_brasa"},
]
const LOGIN_CYCLE_STEP := 0.5
const LOGIN_CYCLE_MAX := 3.0

var state := {}  ## periodo -> {"id", "list": [mision...], "chest": bool}; "login": {...}; "rerolls": {...}
var _last_clicks := -1
var _last_earned := -1.0
var _poll := 0.0
var _dirty := false        ## progreso sin guardar (se guarda como mucho cada SAVE_EVERY segundos)
var _since_save := 0.0
const SAVE_EVERY := 5.0


func _ready() -> void:
	Game.generator_bought.connect(func(_g, n: int): add("buy_gen", n))
	Game.upgrade_bought.connect(func(_u): add("buy_upg", 1))
	Game.prestiged.connect(func(_n): add("prestige", 1))
	Game.achievement_unlocked.connect(func(_a): add("achievement", 1))
	Combat.run_finished.connect(func(_lv, _won, depth: int):
		add("expedition", 1)
		reach("depth", depth))
	Shop.find_opened.connect(func(): add("finds", 1))
	load_state()


func _process(delta: float) -> void:
	_poll += delta
	_since_save += delta
	if _poll < 0.5:
		return
	_poll = 0.0
	refresh()
	_track_counters()
	if _dirty and _since_save >= SAVE_EVERY:
		_save()


func _notification(what: int) -> void:
	if (what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST) and _dirty:
		_save()


## Toques y oro: se suma lo que subieron los contadores desde la última vez.
func _track_counters() -> void:
	var clicks := Game.total_clicks
	var earned := Game.all_time_earned
	if _last_clicks >= 0 and clicks > _last_clicks:
		add("tap", clicks - _last_clicks)
	if _last_earned >= 0.0 and earned > _last_earned:
		add("earn", earned - _last_earned)
	_last_clicks = clicks  # si bajaron (otra partida, reinicio) solo se vuelve a sincronizar
	_last_earned = earned


func _sync_counters() -> void:
	_last_clicks = Game.total_clicks
	_last_earned = Game.all_time_earned


# --- Calendario (hora local) -------------------------------------------------------

func _bias() -> float:
	return float(Time.get_time_zone_from_system().get("bias", 0)) * 60.0


func _local_day(t: float = -1.0) -> int:
	return int(floor(((Saves.now() if t < 0.0 else t) + _bias()) / DAY))


func period_id(period: String) -> String:
	var day := _local_day()
	match period:
		"daily":
			return "d%d" % day
		"weekly":
			return "w%d" % int(floor((day + 3) / 7.0))  # 1/1/1970 fue jueves: semanas de lunes a domingo
	var d := Time.get_datetime_dict_from_unix_time(int(Saves.now() + _bias()))
	return "m%04d-%02d" % [d.year, d.month]


## Segundos hasta que el periodo se renueva.
func resets_in(period: String) -> float:
	var day := _local_day()
	var next_day: int
	match period:
		"daily":
			next_day = day + 1
		"weekly":
			next_day = (int(floor((day + 3) / 7.0)) + 1) * 7 - 3
		_:
			var d := Time.get_datetime_dict_from_unix_time(int(Saves.now() + _bias()))
			var y: int = d.year + (1 if d.month == 12 else 0)
			var m: int = 1 if d.month == 12 else d.month + 1
			next_day = int(Time.get_unix_time_from_datetime_dict({"year": y, "month": m, "day": 1}) / DAY)
	return maxf(0.0, next_day * DAY - _bias() - Saves.now())


# --- Misiones --------------------------------------------------------------------------

## Renueva los periodos que cambiaron y cuenta los días jugados.
func refresh() -> void:
	var dirty := false
	for p in PERIODS:
		if state.get(p, {}).get("id", "") != period_id(p):
			state[p] = {"id": period_id(p), "list": _generate(p), "chest": false}
			dirty = true
	var today := _local_day()
	if int(state.get("seen_day", -1)) != today:
		state["seen_day"] = today
		add("login_days", 1, false)
		dirty = true
	if dirty:
		_save()


func slots(period: String) -> int:
	var extra := 1 if period == "daily" and Shop.tier() >= Shop.Tier.NO_ADS_VIP else 0
	return COUNT[period] + extra


func _feasible(t: Dictionary) -> bool:
	match t.kind:
		"expedition", "depth":
			return Combat.is_playable(1)
		"prestige":
			return Game.relics > 0 or Game.all_time_earned >= Game.prestige_threshold * 0.1
		"achievement":
			return Game.achievements.size() - Game.achievements_unlocked_count() >= int(t.target)
	return true


func _make(period: String, t: Dictionary) -> Dictionary:
	var target := float(t.get("target", 0))
	if t.has("seconds"):
		target = maxf(float(t.min), Game.production_per_second() * float(t.seconds))
	return {"kind": t.kind, "target": target, "progress": 0.0, "claimed": false}


func _generate(period: String, exclude: Array = [], seed_extra := 0) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(period_id(period) + str(seed_extra))
	var pool: Array = POOLS[period].filter(func(t): return _feasible(t) and not exclude.has(t.kind))
	var list := []
	while list.size() < slots(period) and not pool.is_empty():
		var t: Dictionary = pool.pop_at(rng.randi_range(0, pool.size() - 1))
		list.append(_make(period, t))
	return list


func missions(period: String) -> Array:
	refresh()
	var list: Array = state[period].list
	# Al pasar a VIP en mitad del día aparece la misión extra
	while list.size() < slots(period):
		var extra := _generate(period, list.map(func(m): return m.kind), list.size() * 7919)
		if extra.is_empty():
			break
		list.append(extra[0])
	return list


func add(kind: String, amount: float, save := true) -> void:
	var touched := false
	for p in PERIODS:
		for m in state.get(p, {}).get("list", []):
			if m.kind == kind and not m.claimed and m.progress < m.target:
				m.progress = minf(m.target, m.progress + amount)
				touched = true
	if touched:
		_dirty = true
		changed.emit()
		if save:
			_since_save = minf(_since_save, SAVE_EVERY)  # se guarda en el siguiente repaso


## Para metas de "llegar a" (profundidad): cuenta el máximo, no la suma.
func reach(kind: String, value: float) -> void:
	var touched := false
	for p in PERIODS:
		for m in state.get(p, {}).get("list", []):
			if m.kind == kind and not m.claimed and value > m.progress:
				m.progress = minf(m.target, value)
				touched = true
	if touched:
		_save()


func is_done(m: Dictionary) -> bool:
	return m.progress >= m.target


func claimable_count() -> int:
	var n := 0
	for p in PERIODS:
		for m in missions(p):
			if is_done(m) and not m.claimed:
				n += 1
		if can_claim_chest(p):
			n += 1
	return n + (1 if can_claim_login() else 0)


func gold_for(seconds: float) -> float:
	return maxf(100.0, Game.production_per_second() * seconds)


func gems_mult() -> int:
	return VIP_GEMS_MULT if Shop.is_vip() else 1


## Premio de una misión (sin aplicar el multiplicador de oro del nivel de cuenta).
func reward(period: String) -> Dictionary:
	var r: Dictionary = REWARD[period]
	return {"gold": gold_for(r.gold_seconds), "gems": int(r.gems) * gems_mult(), "xp": int(r.xp)}


## Cobra una misión terminada. mult: multiplicador de oro (Shop.reward_free_mult o el del vídeo).
func claim(period: String, index: int, mult: float = -1.0) -> bool:
	var list := missions(period)
	if index < 0 or index >= list.size():
		return false
	var m: Dictionary = list[index]
	if m.claimed or not is_done(m):
		return false
	var r := reward(period)
	m.claimed = true
	_grant_gold(r.gold * (Shop.reward_free_mult() if mult < 0.0 else mult))
	Shop.grant_gems(r.gems)
	Shop.add_season_xp(r.xp)
	_save()
	return true


## Cobrar viendo un vídeo (cuando el vídeo mejora el premio de tu nivel de cuenta).
func claim_with_video(period: String, index: int) -> bool:
	if Shop.reward_video_mult() <= Shop.reward_free_mult():
		return false
	return Shop.show_rewarded(func(): claim(period, index, Shop.reward_video_mult()))


func _grant_gold(amount: float) -> void:
	Game.earn(amount)
	_sync_counters()  # el oro de premio no cuenta para las misiones de "gana oro"


# --- Cofres ------------------------------------------------------------------------------

func can_claim_chest(period: String) -> bool:
	var list := missions(period)
	return not state[period].chest and not list.is_empty() and list.all(func(m): return m.claimed)


func chest_reward(period: String) -> Dictionary:
	var c: Dictionary = CHEST[period]
	var gems := int(c.gems) * gems_mult()
	if c.has("premium_gems") and Shop.season.get("premium", false):
		gems += int(c.premium_gems)
	return {"gems": gems, "item": c.get("item", "")}


func claim_chest(period: String) -> bool:
	if not can_claim_chest(period):
		return false
	var r := chest_reward(period)
	state[period].chest = true
	Shop.grant_gems(r.gems)
	if r.item != "":
		Workshop.add_item(r.item)
	_save()
	return true


# --- Cambiar misión ------------------------------------------------------------------------

func free_rerolls_left() -> int:
	var day := _local_day()
	var used: int = int(state.get("rerolls", {}).get("used", 0)) if int(state.get("rerolls", {}).get("day", -1)) == day else 0
	return maxi(0, int(FREE_REROLLS.get(Shop.tier(), 0)) - used)


func can_reroll(period: String, index: int) -> bool:
	var list := missions(period)
	return period != "monthly" and index >= 0 and index < list.size() and not list[index].claimed \
		and not is_done(list[index])


## Cambia una misión por otra. Gratis si quedan cambios del día; si no, hace falta video=true.
func reroll(period: String, index: int, video := false) -> bool:
	if not can_reroll(period, index):
		return false
	if video:
		return Shop.show_rewarded(_do_reroll.bind(period, index))
	if free_rerolls_left() <= 0:
		return false
	var day := _local_day()
	var r: Dictionary = state.get("rerolls", {})
	state["rerolls"] = {"day": day, "used": (int(r.get("used", 0)) if int(r.get("day", -1)) == day else 0) + 1}
	_do_reroll(period, index)
	return true


func _do_reroll(period: String, index: int) -> void:
	var list := missions(period)
	var count := int(state.get("reroll_seq", 0)) + 1
	state["reroll_seq"] = count
	var fresh := _generate(period, list.map(func(m): return m.kind), 1000 + count)
	if fresh.is_empty():
		return
	list[index] = fresh[0]
	_save()


# --- Bono de conexión -----------------------------------------------------------------------

func login_state() -> Dictionary:
	return state.get("login", {"next": 0, "cycle": 0, "last_day": -1})


func can_claim_login() -> bool:
	return int(login_state().last_day) != _local_day()


func login_mult() -> float:
	return minf(LOGIN_CYCLE_MAX, 1.0 + LOGIN_CYCLE_STEP * int(login_state().cycle))


## Premio del día 'index' (0..6) con el multiplicador de semanas completadas y el VIP.
func login_reward(index: int) -> Dictionary:
	var base: Dictionary = LOGIN[index]
	var m := login_mult()
	var vip := 2.0 if Shop.is_vip() else 1.0
	var r := {}
	if base.has("gold_seconds"):
		r.gold = gold_for(base.gold_seconds) * m * vip
	if base.has("gems"):
		r.gems = int(round(base.gems * m * vip))
	if base.has("boost_hours"):
		r.boost_hours = float(base.boost_hours) * minf(m, 2.0)
	if base.has("item"):
		r.item = base.item
	return r


func claim_login() -> Dictionary:
	if not can_claim_login():
		return {}
	var s := login_state()
	var index: int = s.next
	var r := login_reward(index)
	if r.has("gold"):
		_grant_gold(r.gold)
	if r.has("gems"):
		Shop.grant_gems(r.gems)
	if r.has("boost_hours"):
		Shop.add_boost(r.boost_hours)
	if r.has("item"):
		Workshop.add_item(r.item)
	s.last_day = _local_day()
	s.next = (index + 1) % LOGIN.size()
	if s.next == 0:
		s.cycle = int(s.cycle) + 1
	state["login"] = s
	_save()
	return r


# --- Guardado ---------------------------------------------------------------------------------

func _path() -> String:
	return Saves.save_dir.path_join(FILE)


func load_state() -> void:
	state = {}
	if FileAccess.file_exists(_path()):
		var data = JSON.parse_string(FileAccess.get_file_as_string(_path()))
		if data is Dictionary:
			state = data
	# JSON guarda los números como decimales
	var l: Dictionary = state.get("login", {})
	if not l.is_empty():
		state["login"] = {"next": int(l.get("next", 0)), "cycle": int(l.get("cycle", 0)), "last_day": int(l.get("last_day", -1))}
	_sync_counters()
	refresh()
	changed.emit()


func _save() -> void:
	DirAccess.make_dir_recursive_absolute(Saves.save_dir)
	var f := FileAccess.open(_path(), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(state))
	_dirty = false
	_since_save = 0.0
	changed.emit()
