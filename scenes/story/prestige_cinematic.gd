class_name PrestigeCinematic
extends Cinematic
## "Volver a la superficie" (el prestige) contado como en el lore: la cuadrilla sube con las reliquias,
## se sellan las galerías hondas, las de arriba se vuelven invernaderos y se abre un pozo nuevo.
## Los dibujos están en PrestigeArt. Se puede saltar.

const LINES := [
	"La mina ya no aguanta más. La cuadrilla sube a la superficie con lo que ha encontrado.",
	"Las galerías hondas se sellan para siempre con el emblema de la Orden.",
	"Las de arriba se convierten en invernaderos y viviendas: la mina vieja seguirá dando calor al pueblo.",
	"Al lado se abre un pozo nuevo. Esta vez, la cuadrilla sabe más.",
]

var gained := 0


static func create(relics_gained: int) -> PrestigeCinematic:
	var c := PrestigeCinematic.new()
	c.gained = relics_gained
	return c


func _lines() -> Array:
	return LINES


func _make_art() -> StoryArt:
	return PrestigeArt.new()


func _title_text() -> String:
	var relic_name: String = Themes.current.get("prestige", {}).get("currency", tr("Reliquias"))
	return tr("+%d %s") % [gained, relic_name]  # el tema ya viene traducido


func _subtitle_text() -> String:
	return tr("Toda tu producción: +%s%%") % NumberFormat.format_rate((Game.relic_multiplier() - 1.0) * 100.0)


func _button_text() -> String:
	return tr("A cavar")
