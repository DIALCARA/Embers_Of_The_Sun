class_name Planets
extends RefCounted
## Aspecto de cada planeta: paleta del escenario, cielo, guardián y estilo (filtro de PlanetShaders).
## Un tema lo usa con  "planet": "<id>"  en su JSON. Ver docs/diseno.md.

const ALL := [
	{"id": "tierra", "name": "Tierra", "boss": "Gea", "style": "greek", "style_name": "Cerámica griega",
		"sky": ["e0a070", "d88a5a", "f0c090"], "sky_fx": "dying_sun", "surface": ["e8c8a0", "f8e8d0"],
		"layers": [["d89a6a", "c08050", "f0c090"], ["c88a5a", "a86c40", "e8b080"], ["b87a4a", "9a6034", "d8a070"], ["a86a3a", "8a5028", "c88a5a"]],
		"crystal": "f8e0c0", "crack": "fff0d0", "core": ["f0c080", "fff8e8"], "boss_fx": "gea", "boss_color": "fff0d0", "decor": "meander"},
	{"id": "marte", "name": "Marte", "boss": "Marte", "style": "mosaic", "style_name": "Mosaico romano",
		"sky": ["3a1a14", "8a3a22", "d88a50"], "sky_fx": "two_moons", "surface": ["b0502a", "e08850"],
		"layers": [["d0703a", "a84e28", "e8905a"], ["a06a50", "7a4a38", "c08a6a"], ["7a6a9a", "584a78", "9a8ab8"], ["c03a1a", "8a2010", "e05a2a"]],
		"crystal": "e8d0a0", "crack": "ffb040", "core": ["ff6a20", "ffe0a0"], "boss_fx": "mars", "boss_color": "ff3a2a", "decor": ""},
	{"id": "jupiter", "name": "Júpiter", "boss": "Júpiter", "style": "marble", "style_name": "Mármol y oro",
		"sky": ["8a5a3a", "d8b890", "f0e0c8"], "sky_fx": "storm", "surface": ["e8dcc8", "fff6e8"],
		"layers": [["d8c8b0", "a89880", "f0e4d0"], ["7a8aa0", "4a5a70", "9aaac0"], ["c8a050", "8a6a2a", "e0c070"], ["4a60b8", "222e70", "8aa0ff"]],
		"crystal": "fff0c0", "crack": "d0e8ff", "core": ["6080ff", "f0f4ff"], "boss_fx": "jupiter", "boss_color": "ffd040", "decor": "columns"},
	{"id": "saturno", "name": "Saturno", "boss": "Saturno", "style": "engraving", "style_name": "Grabado antiguo",
		"sky": ["3a3024", "8a7858", "d8c8a0"], "sky_fx": "rings", "surface": ["d8c8a0", "f4ead0"],
		"layers": [["b8a070", "8a7448", "d0bc8c"], ["8a7458", "5a4a34", "a08a6c"], ["5a4a3a", "3a2e24", "74624e"], ["7a5a2a", "4a3418", "a07a40"]],
		"crystal": "f0e0b0", "crack": "f0d890", "core": ["c89a40", "fff0c0"], "boss_fx": "saturn", "boss_color": "f0e0b0", "decor": "gears"},
	{"id": "urano", "name": "Urano", "boss": "Urano", "style": "glass", "style_name": "Vidriera celeste",
		"sky": ["061430", "103a7a", "2a8ab0"], "sky_fx": "constellations", "surface": ["8ad8e8", "e0ffff"],
		"layers": [["40b0c8", "1a7090", "80d8e8"], ["2a6ab0", "143a78", "4a90d0"], ["3a2a98", "181058", "5a4ac0"], ["7a2aa0", "3a0e60", "b060e0"]],
		"crystal": "c8ffff", "crack": "f0b0ff", "core": ["a060ff", "f8f0ff"], "boss_fx": "uranus", "boss_color": "fff0a0", "decor": ""},
	{"id": "neptuno", "name": "Neptuno", "boss": "Neptuno", "style": "watercolor", "style_name": "Acuarela abisal",
		"sky": ["061a40", "1a4a8a", "4a8ac8"], "sky_fx": "diamond_rain", "surface": ["5a9ad0", "b0e0ff"],
		"layers": [["3a74b8", "1e4a88", "6a9ad8"], ["24508e", "12306a", "3a6ab0"], ["163a7a", "0a1e50", "2a5aa0"], ["0e2a66", "06123a", "2a6ab8"]],
		"crystal": "f0ffff", "crack": "60f0ff", "core": ["2a90ff", "e0fcff"], "boss_fx": "neptune", "boss_color": "60f0e0", "decor": "bubbles"},
	{"id": "venus", "name": "Venus", "boss": "Venus", "style": "nouveau", "style_name": "Art nouveau",
		"sky": ["c89a30", "e8c060", "f8e8a0"], "sky_fx": "clouds", "surface": ["c8b040", "f0e080"],
		"layers": [["b89a30", "8a7018", "d8c050"], ["6a8a3a", "3a5a1e", "8aaa50"], ["9a3a7a", "5a1a48", "c05aa0"], ["4ab82a", "1a6a10", "8ae050"]],
		"crystal": "ffd0f0", "crack": "c0ff50", "core": ["ff50c0", "fff0ff"], "boss_fx": "venus", "boss_color": "ff80d0", "decor": "vines"},
	{"id": "mercurio", "name": "Mercurio", "boss": "Mercurio", "style": "split", "style_name": "Fuego y hielo",
		"sky": ["000000", "1a1414", "3a2a2a"], "sky_fx": "huge_sun", "surface": ["9a9490", "d0ccc8"],
		"layers": [["8a8480", "5a5450", "a8a29e"], ["6a6460", "403a38", "8a8480"], ["4a4440", "2a2624", "6a6460"], ["3a3430", "1a1614", "6a6460"]],
		"crystal": "ffffff", "crack": "ffffff", "core": ["e0e0e0", "ffffff"], "boss_fx": "mercury", "boss_color": "ffffff", "decor": "craters"},
	{"id": "sol", "name": "El Sol", "boss": "¿?", "style": "gilded", "style_name": "Manuscrito con pan de oro",
		"sky": ["101a60", "2a3a90", "a04020"], "sky_fx": "corona", "surface": ["ffc040", "fff0a0"],
		"layers": [["ffb030", "d07010", "ffd060"], ["c04010", "802008", "e06020"], ["2a3a90", "101a60", "4a5ab0"], ["c03010", "701004", "e05020"]],
		"crystal": "fff0a0", "crack": "fff8c0", "core": ["ffd040", "ffffff"], "boss_fx": "sun", "boss_color": "fff0a0", "decor": ""},
]

## Aspecto por defecto (temas sin planeta): la paleta de la Tierra en vectorial, sin filtro.
const DEFAULT := {
	"id": "", "name": "", "boss": "", "style": "", "style_name": "Vectorial",
	"sky": ["0b0e26", "2a2452", "9a5248"], "sky_fx": "dying_sun", "surface": ["8fa4ba", "dbe6f2"],
	"layers": [["7a5236", "4e321f", "8e6444"], ["5e5e70", "3c3c4a", "74748a"], ["3a2f66", "1f1a3a", "54469a"], ["6e2a1c", "3e140e", "8a3a22"]],
	"crystal": "8fd8ff", "crack": "ff7a2a", "core": ["ff7a2a", "fff3b0"], "boss_fx": "eyes", "boss_color": "ff3a3a", "decor": "",
}


static func by_id(id: String) -> Dictionary:
	for p in ALL:
		if p.id == id:
			return p
	return DEFAULT
