class_name IntroCinematic
extends Cinematic
## La intro: siete escenas que meten al jugador en la historia (docs/lore.md).
## Sale la primera vez que se abre el juego y desde Opciones → "Ver la historia".
## Los dibujos están en IntroArt.

## Una frase por escena (tools/i18n.py las lee de aquí).
const LINES := [
	"Hace generaciones que el Sol se apaga.",
	"Cada invierno dura más que el anterior. Hoy la escarcha lo cubre todo.",
	"La gente sobrevive bajo tierra, donde aún llega el calor del planeta. Cavar es seguir vivo.",
	"Cuenta la leyenda que los dioses partieron el fuego del Sol en Brasas y las escondieron en el corazón de los mundos.",
	"Hace trescientos años, la capitana Elva Soler bajó a buscarlas con una expedición de cien personas. Nadie volvió.",
	"La Orden de los Excavadores olvidó su misión. Hoy te nombra jefe de cuadrilla y te entrega una mina abandonada.",
	"Cava hasta el corazón del mundo. Reúne las Brasas. Enciende el Sol.",
]


func _lines() -> Array:
	return LINES


func _make_art() -> StoryArt:
	return IntroArt.new()


func _title_text() -> String:
	return "Embers of the Sun"


func _button_text() -> String:
	return tr("Empezar")


func _on_finish() -> void:
	Settings.mark_intro_seen()
