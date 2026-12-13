extends Node
## Sonido, música y vibración de cada acción, en un único sitio.
## La interfaz solo dice QUÉ pasó (Feedback.tap(), Feedback.music("mina")), no CÓMO se siente.
## Los efectos se generan con tools/gen_sounds.py y la música con tools/gen_music.py.

const SOUNDS := {
	"tap": preload("res://assets/sfx/tap.wav"),
	"buy": preload("res://assets/sfx/buy.wav"),
	"collect": preload("res://assets/sfx/collect.wav"),
	"achievement": preload("res://assets/sfx/achievement.wav"),
	"page": preload("res://assets/sfx/page.wav"),
	"rescue": preload("res://assets/sfx/rescue.wav"),
	"quake": preload("res://assets/sfx/quake.wav"),
	"whoosh": preload("res://assets/sfx/whoosh.wav"),
	"dig": preload("res://assets/sfx/dig.wav"),
	"gold": preload("res://assets/sfx/gold.wav"),
	"geode": preload("res://assets/sfx/geode.wav"),
	"hurt": preload("res://assets/sfx/hurt.wav"),
	"shield": preload("res://assets/sfx/shield.wav"),
	"warn": preload("res://assets/sfx/warn.wav"),
	"win": preload("res://assets/sfx/win.wav"),
	"lose": preload("res://assets/sfx/lose.wav"),
}
const VOLUME := {"tap": -6.0, "dig": -4.0, "gold": -6.0, "page": -4.0, "warn": -3.0, "whoosh": -2.0}

## Pistas de música (bucles). Se cargan al sonar por primera vez.
const MUSIC := {
	"mina": "res://assets/music/mina.wav",
	"expedicion": "res://assets/music/expedicion.wav",
	"gea": "res://assets/music/gea.wav",
	"historia": "res://assets/music/historia.wav",
}
const MUSIC_DB := -4.0  # la música, algo por debajo de los efectos (en el altavoz del móvil, audible)
const FADE := 1.2

var _players := {}
var _music: Array[AudioStreamPlayer] = []
var _active := 0           ## cuál de los dos reproductores de música suena ahora
var _track := ""           ## la pista que toca (aunque la música esté apagada)
var _playing := ""         ## la que suena de verdad
var _tween: Tween


func _ready() -> void:
	for key in SOUNDS:
		var p := AudioStreamPlayer.new()
		p.stream = SOUNDS[key]
		p.max_polyphony = 6  # varios toques rápidos se solapan en vez de cortarse
		p.volume_db = VOLUME.get(key, 0.0)
		add_child(p)
		_players[key] = p
	for i in 2:  # dos reproductores para fundir una pista con la siguiente
		var m := AudioStreamPlayer.new()
		m.volume_db = -80.0
		add_child(m)
		_music.append(m)
	Settings.changed.connect(_sync_music)


# --- Efectos --------------------------------------------------------------------------------

## Toque principal: golpe seco con tono ligeramente distinto cada vez (no cansa al oído).
func tap() -> void:
	_play("tap", randf_range(0.9, 1.12))
	_vibrate(8, 0.25)


func buy() -> void:
	_play("buy", randf_range(0.97, 1.03))
	_vibrate(18, 0.5)


func collect() -> void:
	_play("collect")
	_vibrate(35, 0.7)


## Logro o hito de un generador.
func achievement() -> void:
	_play("achievement")
	_vibrate(25, 0.5)


## Pasar de escena en una cinemática.
func page() -> void:
	_play("page", randf_range(0.95, 1.05))


## Un Hundido liberado (llave de brasa, jaula de raíces, cámara de Gea).
func rescue() -> void:
	_play("rescue")
	_vibrate(40, 0.6)


## Retumbo grande: prestige, cambio de fase de Gea.
func quake() -> void:
	_play("quake")
	_vibrate(120, 0.8)


## Bajar o subir por la Grieta.
func whoosh() -> void:
	_play("whoosh")


## Expediciones: romper un bloque.
func dig() -> void:
	_play("dig", randf_range(0.85, 1.15))
	_vibrate(6, 0.2)


## Expediciones: recoger oro o una geoda.
func pickup(geode: bool) -> void:
	if geode:
		_play("geode", randf_range(0.97, 1.03))
		_vibrate(20, 0.4)
	else:
		_play("gold", randf_range(0.92, 1.1))


## Expediciones: te golpean (el escudo lo absorbe o pierdes un corazón).
func hurt(absorbed: bool) -> void:
	_play("shield" if absorbed else "hurt", randf_range(0.95, 1.05))
	_vibrate(30 if absorbed else 90, 0.5 if absorbed else 1.0)


## Expediciones: algo va a caer o a atacar.
func warn() -> void:
	_play("warn", randf_range(0.9, 1.1))


## Fin de una expedición.
func result(won: bool) -> void:
	_play("win" if won else "lose")
	_vibrate(60 if won else 40, 0.7)


func _play(key: String, pitch: float = 1.0) -> void:
	if not Settings.sound_enabled:
		return
	var p: AudioStreamPlayer = _players[key]
	p.pitch_scale = pitch
	p.play()


func _vibrate(ms: int, amplitude: float) -> void:
	if Settings.vibration_enabled and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms, amplitude)


# --- Música ---------------------------------------------------------------------------------

## Cambia la pista de fondo (con fundido). La recuerda aunque la música esté apagada.
func music(track: String) -> void:
	_track = track
	_sync_music()


func current_music() -> String:
	return _playing


func _sync_music() -> void:
	var want := _track if Settings.music_enabled else ""
	if want == _playing:
		return
	_playing = want
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel()
	var old := _music[_active]
	if old.playing:
		_tween.tween_property(old, "volume_db", -80.0, FADE).set_trans(Tween.TRANS_SINE)
		_tween.chain().tween_callback(old.stop)
	if want == "":
		return
	_active = 1 - _active
	var p := _music[_active]
	p.stream = _load(want)
	p.volume_db = -40.0
	p.play()
	_tween.tween_property(p, "volume_db", MUSIC_DB, FADE).set_trans(Tween.TRANS_SINE)


func _load(track: String) -> AudioStream:
	var s: AudioStream = load(MUSIC[track])
	var w := s as AudioStreamWAV
	if w and w.loop_mode == AudioStreamWAV.LOOP_DISABLED:  # bucle completo (por si el .import no lo marca)
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(w.get_length() * w.mix_rate)
	return s
