extends Node
## Taller de la Orden (la caseta de la superficie; historia en docs/lore.md).
## Inventario de objetos especiales: se ganan con el bono de conexión (día 7) y los cofres
## semanales y mensuales. Con ellos y con las geodas de las expediciones se mejora a la cuadrilla
## (CREW) y se forjan llaves de brasa para liberar a los Hundidos (la primera expedición).
## Ferra lo abre con el primer objeto o la primera reliquia; cada reliquia trae una página del diario de Elva Soler.
## Es de la cuenta (no de una partida): <save_dir>/workshop.json

signal changed
signal item_granted(id: String, amount: int)
## Se liberó un Hundido con una llave (index 0 = el primero: main muestra RescueCinematic).
## Una talla subió de nivel: el Hundido 'index' cuenta el capítulo 'chapter' (0..4) de su historia.
signal chapter_unlocked(index: int, chapter: int)
signal sunken_freed(index: int)
## Ferra forjó una pieza de la Brida (id de BRIDA).
signal brida_forged(id: String)

const FILE := "workshop.json"
## id -> nombre (en español; se traduce al mostrarlo) y rareza
const ITEMS := {
	"engranaje_brasa": {"name": "Engranaje de Brasa", "rarity": "especial",
		"desc": "Forjado con mineral de brasa. Es el corazón de cualquier máquina mejorada."},
	"caja_piezas": {"name": "Caja de piezas", "rarity": "raro",
		"desc": "Repuestos que la Orden envía cada semana a sus mejores cuadrillas."},
	"plano_dorado": {"name": "Plano dorado", "rarity": "legendario",
		"desc": "Un plano original de Elva Soler, sacado del archivo de la Orden."},
}

## Diario de Elva Soler: la primera página llega al abrir el taller y cada reliquia trae otra.
const PAGES := [
	"Hoy hemos bajado cien. La Orden canta en los túneles. Vamos a traer el fuego de vuelta.",
	"Las raíces nos siguen. Tomás dice que es el viento. Aquí abajo no hay viento.",
	"Hemos encontrado un templo. En la pared, una mujer de piedra con los brazos abiertos: Gea.",
	"La Brasa existe. La he visto. Late como un corazón. Juraría que dentro hay alguien.",
	"Gea no nos deja irnos. Dice que no somos los primeros que intentan llevarse el fuego.",
	"Si alguien lee esto: no le hagáis daño a los Hundidos. Somos nosotros.",
]

## La cuadrilla: cada nivel multiplica la producción de sus generadores (ids del tema excavadora).
## Ferra no produce: mejora el equipo de las expediciones (potencia y escudos).
const CREW := {
	"bram": {"name": "Bram, el minero", "gens": ["pico", "minero"], "mult": 2.0,
		"desc": "Picos y mineros producen x2 por nivel. En la bajada: un pico más cada 2 niveles."},
	"nita": {"name": "Nita, la dinamitera", "gens": ["dinamita", "cantera"], "mult": 2.0,
		"desc": "La brigada de dinamita y la mina a cielo abierto producen x2 por nivel. En la bajada: una dinamita más cada 2 niveles."},
	"ada": {"name": "Ada, la ingeniera", "gens": ["taladro", "excavadora", "tuneladora", "laser", "gusano", "manto"], "mult": 1.5,
		"desc": "Todas las máquinas producen x1.5 por nivel. En la bajada: ves una fila más por nivel."},
	"ferra": {"name": "Ferra, la forjadora", "gens": [], "mult": 1.0,
		"desc": "Expediciones: +20% de potencia por nivel y un escudo más en los niveles 3 y 5."},
}
const MAX_LEVEL := 5
## Coste de cada nivel (índice = nivel que se compra - 1). Las geodas salen de las expediciones.
const LEVEL_COST := [
	{"geodes": 5},
	{"geodes": 12, "caja_piezas": 1},
	{"geodes": 25, "caja_piezas": 1, "engranaje_brasa": 1},
	{"geodes": 45, "caja_piezas": 2, "engranaje_brasa": 1},
	{"geodes": 75, "caja_piezas": 2, "engranaje_brasa": 2, "plano_dorado": 1},
]
const FERRA_POWER := 0.2

## Los Hundidos: cien excavadores de la primera expedición. Cada llave de brasa libera a uno
## (+2% de producción para siempre). A Elva Soler solo la suelta Gea: quedan 99 para las llaves.
const SUNKEN_MAX := 99
const SUNKEN_BONUS := 0.02
## Se forjan con el plano de Elva cuando el diario confirma quiénes son (página 6).
const KEY_PAGE := 6
## Antes de Gea, cada llave cuesta KEY_BASE + KEY_STEP por liberado (5, 6, 7… : 95 geodas para los 10 de Gea).
const KEY_BASE := 5
const KEY_STEP := 1
## Después de Gea (docs/lore.md → Completar los 99): Gea dice dónde están y la llave cuesta siempre
## lo mismo; con 25 liberados, la llave maestra de Rosa y Ferra libera a varios a la vez; y en las
## expediciones aparecen Hundidos atrapados que se liberan al perforarlos.
const KEY_AFTER_GEA := 15
const MASTER_AT := 25
const MASTER_FREES := 5
const MASTER_COST := 60
## Cada liberado trae 1 geoda al día (conocen las vetas); se acumulan como mucho 2 días.
const GEODES_PER_SUNKEN_DAY := 1.0
const GEODE_BANK_DAYS := 2.0
## Cuadrilla de expedición: un miembro baja solo unas horas y vuelve con geodas (sin jugar).
## Duración en horas -> geodas base; cada nivel del miembro suma más cuanto más larga es la salida.
## Huecos (cuántos pueden estar fuera a la vez): se abren con los liberados, que conocen las galerías.
const TRIP_GEODES := {2: 2, 4: 3, 8: 5}
const TRIP_SLOT_AT := [0, 4, 8]
## Escenas de la Orden que vuelve (25, 50, 75) y el final de la Tierra con los 99 (y Elva).
const CROWD_AT := [25, 50, 75]
## Los primeros tienen nombre y una frase al volver.
const SUNKEN := [
	{"name": "Tomás", "line": "«Vale. No era el viento.»"},
	{"name": "Irene, la cartógrafa", "line": "«Trescientos años y sigo sabiendo dónde está el norte.»"},
	{"name": "Gaspar, el cocinero", "line": "«¿Alguien tiene hambre? Yo llevo tres siglos sin comer.»"},
	{"name": "Lucía, la farolera", "line": "«Mi farol se apagó. No dejes que se apague el tuyo.»"},
	{"name": "Rosa, la herrera", "line": "«Así que tú llevas ahora mi taller, Ferra. Lo has cuidado bien.»"},
	{"name": "Hugo, el cantor", "line": "«La Orden cantaba en los túneles. ¿Todavía os sabéis la canción?»"},
	{"name": "Mateo, el aprendiz", "line": "«La capitana sigue ahí abajo. Prométeme que irás a por ella.»"},
	{"name": "Dolores, la vigía", "line": "«Gea nos tuvo miedo. Ahora le toca escucharnos.»"},
]

## Las reliquias de la Tierra son objetos de la primera expedición (docs/lore.md → Reliquias).
## La primera reliquia es la primera de esta lista, y así sucesivamente; pasadas las doce, el resto
## son "fragmentos" sin nombre. Solo cuentan la historia: el bonus es el de siempre (+10% cada una).
const RELICS := [
	{"name": "La brújula de Elva", "desc": "La aguja no apunta al norte: apunta hacia abajo, hacia la Brasa."},
	{"name": "El casco de Tomás", "desc": "Abollado por una raíz. La linterna aún guarda un poco de calor."},
	{"name": "Los mapas de Irene", "desc": "Galerías que ya no existen y otras que nadie ha excavado todavía."},
	{"name": "El cucharón de Gaspar", "desc": "Grabado con cien muescas: una por cada boca que alimentaba."},
	{"name": "El farol de Lucía", "desc": "Apagado. El cristal tiene una grieta en forma de raíz."},
	{"name": "El martillo de Rosa", "desc": "La herrera de la primera expedición. Ferra lo reconoce al instante."},
	{"name": "La flauta de Hugo", "desc": "Al soplarla suena la canción que la Orden cantaba en los túneles."},
	{"name": "El silbato de Mateo", "desc": "El aprendiz lo usaba para avisar de derrumbes. Nadie lo oyó a tiempo."},
	{"name": "El catalejo de Dolores", "desc": "La vigía lo apuntaba hacia arriba, esperando ver el cielo otra vez."},
	{"name": "La campana de la Orden", "desc": "Tocaba al bajar y al subir. Solo llegó a tocar una vez."},
	{"name": "Un jirón del estandarte", "desc": "Un sol dorado sobre negro. Los colores de la Orden no han cambiado."},
	{"name": "La primera llave", "desc": "Una llave de brasa rota. Elva ya intentó abrir algo antes que tú."},
]

## Colección de minerales: dos por expedición (niveles 1-4). Al ganar puede salir uno que aún no
## tengas (seguro tras dos victorias sin suerte). Cada uno: +1% de producción; la colección
## completa, +5% más. Se guarda en el taller y nunca se pierde.
const MINERALS := {
	"ambar_raiz": {"level": 1, "color": "e8a040", "name": "Ámbar de raíz",
		"desc": "Resina con una raíz dentro. Si lo miras mucho rato, la raíz se mueve."},
	"pirita_pozo": {"level": 1, "color": "d8c060", "name": "Pirita del pozo",
		"desc": "El oro de los tontos. Tomás llevaba los bolsillos llenos."},
	"obsidiana_casco": {"level": 2, "color": "6a5a7a", "name": "Obsidiana de casco",
		"desc": "Vidrio negro con la forma de un casco de la Orden fundida en él."},
	"granate_galeria": {"level": 2, "color": "c03040", "name": "Granate de galería",
		"desc": "Crece en las paredes donde los Hundidos se apoyaron durante siglos."},
	"cuarzo_solar": {"level": 3, "color": "ffe08a", "name": "Cuarzo solar",
		"desc": "Luz del Sol antiguo atrapada en la piedra. Calienta las manos."},
	"opalo_selene": {"level": 3, "color": "c8d4f0", "name": "Ópalo de Selene",
		"desc": "Brilla con luz de plata aunque no haya Luna en el cielo."},
	"basalto_brasa": {"level": 4, "color": "ff6a2a", "name": "Basalto de brasa",
		"desc": "Por las grietas se ve el rojo de dentro. No se enfría nunca."},
	"lagrima_gea": {"level": 4, "color": "b8622e", "name": "Lágrima de Gea",
		"desc": "Una gota de barro cocido que late, muy despacio, como un corazón."},
}
## La Brida de Elva (docs/lore.md → La Brida y los minerales): una pieza por mundo. La de la Tierra,
## el bocado, se forja con la colección de minerales completa como guía (los minerales no se gastan).
## Las demás llegarán con los minerales de los otros planetas.
const BRIDA := {
	"bocado": {"planet": "tierra", "cost": 25, "name": "El bocado de la Brida",
		"desc": "La primera pieza de la Brida: el bocado que sujeta el fuego. Ferra lo forjó con los ocho minerales de la Tierra como guía."},
}
const BRIDA_PIECES := 8   ## piezas que tendrá la Brida entera (una por planeta)
const BRIDA_BONUS := 0.10 ## producción por pieza forjada
const MINERAL_BONUS := 0.01
const COLLECTION_BONUS := 0.05
const MINERAL_CHANCE := 0.35
const MINERAL_PITY := 2  ## victorias seguidas sin mineral tras las que el siguiente es seguro

## Tallas del pico (docs/lore.md → Las tallas de los Hundidos). Ferra abre tres huecos en el pico
## (al liberar a 1, 4 y 8 Hundidos), pero no sabe tallar la luz: cada Hundido con nombre recuerda
## un oficio y sabe hacer una talla. Se mejoran con gemas (+ unas geodas) hasta el nivel 5; solo
## hacen efecto engarzadas. Cada nivel desbloquea un capítulo de su historia (la primera
## expedición contada desde dentro: completa lo que Elva calló en el diario).
const CUTS := [
	{"id": "golpe", "color": "ffb040", "name": "Talla de golpe", "effect": "Golpes +%d%%", "step": 25},
	{"id": "rumbo", "color": "5ad0c0", "name": "Talla de rumbo", "effect": "Minerales: +%d%% de probabilidad. Si ya tienes los de esa expedición, geodas extra", "step": 6},
	{"id": "sustento", "color": "8ed06a", "name": "Talla de sustento", "effect": "Ganancias sin jugar +%d%%", "step": 6},
	{"id": "farol", "color": "ffe08a", "name": "Talla de farol", "effect": "Cofres perdidos un %d%% más a menudo", "step": 10},
	{"id": "forja", "color": "ff6a3a", "name": "Talla de forja", "effect": "El taller cobra un %d%% menos de geodas", "step": 8},
	{"id": "canto", "color": "6a9aff", "name": "Talla de canto", "effect": "Producción +%d%%", "step": 5},
	{"id": "aviso", "color": "d0d8e8", "name": "Talla de aviso", "effect": "+%d escudos en las expediciones", "step": 0},
	{"id": "vigia", "color": "b07aff", "name": "Talla de vigía", "effect": "El multiplicador dura un %d%% más", "step": 10},
]
const CUT_MAX := 5
const CUT_GEMS := [20, 40, 80, 150, 250]
const CUT_GEODES := [2, 4, 6, 8, 10]
const SOCKET_AT := [1, 4, 8]  ## Hundidos liberados para abrir cada hueco
## Historias de los Hundidos: [título, texto] por nivel de su talla (mismo orden que SUNKEN).
const CHAPTERS := [
	[  # Tomás
		["El viento", "«Fui el primero en oír las raíces. Dije que era el viento para que nadie se asustara. Ya sabía que mentía, pero alguien tenía que reírse.»"],
		["El pico de la suerte", "«Mi pico tenía una muesca por cada derrumbe del que salí. Bajamos con veintitrés. La capitana decía que la suerte no existe. Yo la llevaba en el mango.»"],
		["La votación", "«Cuando las raíces nos rodearon, cuarenta quisimos volver. Votamos. La capitana habló toda la noche y por la mañana bajamos todos. En su diario no sale la votación.»"],
		["Delante", "«Cuando Gea despertó, las raíces vinieron a por los de atrás. Me puse delante. Fui el primero en quedarme quieto. Desde la roca seguía oyendo a los demás.»"],
		["No era el viento", "«Trescientos años guardando una galería sin oro. Cuando bajaste a por mí igualmente, supe que la Orden había vuelto. Vale. No era el viento. Nunca lo fue.»"],
	],
	[  # Irene
		["El norte", "«Dibujé cada galería que abrimos. Aquí abajo las brújulas se vuelven locas, así que aprendí a orientarme por el calor: el norte de aquí abajo es la Brasa.»"],
		["La brújula de la capitana", "«La brújula de Elva no se volvía loca: apuntaba siempre hacia abajo. Ella ya lo sabía antes de bajar. Nunca nos dijo de dónde la había sacado.»"],
		["El túnel que no salía en los mapas", "«Junto al templo encontré un túnel que bajaba más allá del núcleo. La capitana me pidió que no lo dibujara. Lo dibujé igual, en el margen.»"],
		["El mapa partido", "«Cuando todo se torció, partí mi mapa en dos: una mitad para mí y otra para Mateo, por si alguno salía. Ninguno salió. Las mitades siguen ahí abajo.»"],
		["Hacia dónde", "«Ese túnel no era un error: es un camino, y empieza en la cámara de Gea. Cuando lo cruces, llévame contigo. Quiero dibujar lo que hay al otro lado.»"],
	],
	[  # Gaspar
		["Cien raciones", "«Cada noche servía cien raciones y hacía una muesca en el cucharón. Si sobraba un plato, habíamos perdido a alguien. Durante semanas no sobró ninguno.»"],
		["Sopa de raíz", "«Cuando se acabó la comida de arriba, cociné raíces. Las mismas que nos seguían. Tomás decía que sabían a viento. Nadie se quejó: estaban calientes.»"],
		["El plato de la capitana", "«La capitana casi nunca comía. Me daba su ración para los más jóvenes y escribía mientras los demás cenaban. Eso tampoco lo apuntó en el diario.»"],
		["La última cena", "«La noche antes del templo cantamos y comimos lo último que quedaba. Conté cien. Por la mañana, Elva fue sola hacia la Brasa y nos pidió que la esperásemos.»"],
		["Un plato de más", "«Ahora vuelvo a cocinar para la cuadrilla. Cada noche pongo un plato de más, el de la capitana. Que cuando vuelva haya algo caliente esperándola.»"],
	],
	[  # Lucía
		["La farolera", "«Mi oficio era que nunca faltara luz. Cien faroles, cien mechas. Si uno se apagaba, yo bajaba a encenderlo, aunque fuera al fondo de la galería.»"],
		["Luz de antes", "«En la capa de cristal, las gemas se encendían a nuestro paso: luz del Sol de antes. Llené un farol con ellas y no se apagó en una semana.»"],
		["Detrás de la capitana", "«Elva me pidió que la alumbrara hasta la Brasa. A los demás les dijo que se quedaran atrás. Yo fui la única que la vio tocarla.»"],
		["Lo que miraba", "«Cuando Elva puso las manos en la Brasa, mi farol se apagó. En la oscuridad, algo nos miró desde dentro del fuego. No era Gea. Era alguien joven, y estaba muy cansado.»"],
		["No lo abras", "«Ferra lleva el fuego en un farol cerrado. Elva lo tocó con las manos desnudas. Por eso te lo digo: no dejes que se apague el tuyo, y no lo abras nunca.»"],
	],
	[  # Rosa
		["El taller", "«La caseta de arriba era mía. Ahí forjé las herramientas de los cien. Ferra la ha cuidado bien, aunque ha cambiado el yunque de sitio. Ya se lo diré.»"],
		["El plano", "«Elva me enseñó un plano: unas riendas de mineral de brasa. Le dije que faltaba una pieza y que esa pieza no estaba en la Tierra. Me contestó que ya la encontraríamos.»"],
		["La primera llave", "«Forjé una llave con el mineral del templo. Elva quiso abrir con ella algo que no era una puerta. La llave se partió en su mano.»"],
		["Sin terminar", "«Bajamos con las riendas sin terminar. Yo lo sabía y la capitana lo sabía. Ninguna lo dijo en voz alta. Esa es la parte que falta en el diario.»"],
		["Nuestro taller", "«Así que tú llevas ahora mi taller, Ferra… No: nuestro taller. Esas riendas no las va a terminar una sola persona. Hacen falta muchas manos.»"],
	],
	[  # Hugo
		["La canción de la Orden", "«La Orden cantaba al bajar para no tener miedo. Yo marcaba el ritmo con el pico. Cien voces en un túnel suenan como si la montaña cantara contigo.»"],
		["La estrofa que falta", "«Hay una estrofa que ya nadie canta: la de volver. Elva me pidió que no la cantáramos al bajar. Decía que pensar en subir daba mala suerte.»"],
		["Cuarenta voces", "«La noche de las raíces, cuarenta dejaron de cantar: querían volver. La capitana habló hasta el amanecer y al final cantamos todos. No sé si convencidos o cansados.»"],
		["Cantar dentro de la roca", "«Mientras la roca nos cubría, seguí cantando. Primero éramos cien, luego cincuenta, luego yo solo. Dicen que Gea escuchó. Por eso la canción no se perdió.»"],
		["La estrofa de volver", "«Ahora la canto entera, también la estrofa que Elva prohibió. Volver no da mala suerte. Volver es lo que estás haciendo con cada uno de nosotros.»"],
	],
	[  # Mateo
		["El aprendiz", "«Tenía catorce años y un silbato. Mi trabajo era avisar de los derrumbes. Elva me dejó bajar porque nadie oía las grietas como yo.»"],
		["El mensaje", "«Antes del templo, la capitana me dio una carta para la Orden y me mandó subir. Era el más joven. Subí durante tres días… y me di la vuelta. No podía dejarlos.»"],
		["La carta", "«Nunca la entregué. Decía que, si no volvíamos, la Orden no debía buscarnos: que no valía la pena arriesgar a nadie más. La quemé para no tener que obedecerla.»"],
		["Demasiado tarde", "«Cuando Gea despertó, oí la grieta antes que nadie y soplé el silbato con todas mis fuerzas. Nadie lo oyó a tiempo. Llevo trescientos años soplándolo por dentro.»"],
		["Prométemelo", "«Tú hiciste lo que la carta prohibía: viniste a buscarnos. Prométeme que irás a por la capitana, aunque ella misma te pidiera que no.»"],
	],
	[  # Dolores
		["La vigía", "«Mi trabajo era mirar arriba, por si el pozo se cerraba. El último día que vi el cielo era rojo, como ahora. Pensé que al volver estaría azul.»"],
		["La cara en la pared", "«En el templo vi a Gea antes que nadie: una cara en la roca que abría los ojos. Nos miró uno por uno, como quien cuenta a sus hijos.»"],
		["El aviso", "«Gea habló antes de que Elva tocara la Brasa. Dijo: “Marchaos y os dejaré ir.” Lo oímos todos. En el diario solo sale lo que dijo después.»"],
		["Miedo", "«Elva no se fue. Tocó la Brasa y Gea gritó como una madre que ve el fuego cerca de sus hijos. No nos castigó por odio. Nos castigó por miedo.»"],
		["Le toca escucharnos", "«Gea nos tuvo miedo trescientos años. Tú le has demostrado que el fuego se puede cuidar. Ahora le toca escucharnos. Y a mí, por fin, mirar arriba otra vez.»"],
	],
]

## Reflejos de Selene (no puede hablar: muestra recuerdos). Los principales llegan por progreso
## (SELENE_MAIN, condición en _selene_main_unlocked); los de la Noche de Selene rotan por ediciones.
const SELENE_MAIN := [
	"En el agua quieta de la mina aparece la Luna, aunque arriba no se ve. En el reflejo, un carro de fuego cruza el cielo y se tuerce. La figura de plata no habla: solo mira hacia el Sol.",
	"Esta vez el reflejo dura más: un rayo, un carro que cae y un muchacho que sigue vivo entre las llamas. La mujer de plata te mira como quien pide ayuda.",
]
const SELENE_NIGHT := [
	"Dos niños de luz corren por un palacio de oro. Uno deja estelas de plata; el otro, de fuego.",
	"Un muchacho suplica a su padre junto a cuatro caballos de fuego. El padre duda, y al final asiente.",
	"La Tierra vista desde lo alto, verde y templada, antes del Largo Invierno.",
	"Una mujer con un farol baja por un pozo. La luz de plata la sigue hasta que la pierde en la oscuridad.",
	"Los herreros de los dioses golpean el Sol. Cada martillazo arranca una chispa que cae muy lejos.",
	"Cada siglo, la Luna brilla un poco menos. Alguien guarda su última luz para algo que aún no ha llegado.",
]

## Cartas de la Junta (docs/lore.md → La Orden): una por planeta, cada vez más exigentes.
## La de la Tierra llega al abrir la capa de cristal y trae material de verdad.
const JUNTA := {
	"tierra": {"depth": 3, "items": {"caja_piezas": 2},
		"text": "Jefe de cuadrilla: nos llegan noticias de que tu mina vuelve a producir. La Orden cuida de quien trabaja. Te enviamos dos cajas de piezas para tus máquinas; a cambio, como es costumbre, la Junta retendrá una parte de lo que saques. Sigue así y no te metas en leyendas: el oro es lo que mantiene encendidas las estufas."},
}

## Elva en el taller, después de que Gea la suelte (docs/lore.md → Elva Soler después del rescate).
## Vuelve con lo que sabe y con una idea equivocada: las Brasas a cualquier precio, y la Brida en manos de una sola persona.
## Una frase por visita, en orden.
const ELVA_LINES := [
	"Elva: «Trescientos años y la mina sigue en pie. Bien. Ahora, las Brasas. Todas. Cueste lo que cueste.»",
	"Elva: «Cuando toqué la Brasa, algo me miró desde dentro. No era Gea. No sé qué era.»",
	"Elva: «La Brida la sostendré yo. Es mi plano y es mi deuda. Nadie más tiene que cargar con eso.»",
	"Elva: «Yo bajé con las manos desnudas a por el fuego. Ferra lo lleva en un farol. Ahí está la diferencia.»",
	"Elva: «Noventa y nueve personas me siguieron. Cada llave que forjas me devuelve un nombre.»",
]

## La perforadora de Ada (la de las expediciones): tres piezas que se mejoran con geodas.
## Si una expedición sale mal, te quedas las geodas: mejorar la perforadora es el camino para reintentarla.
const DRILL := {
	"broca": {"name": "Broca", "desc": "La roca se rompe con menos golpes y cada golpe calienta un 8% menos por nivel."},
	"blindaje": {"name": "Blindaje", "desc": "Un escudo más en los niveles 2 y 4; un corazón más en el 5."},
	"motor": {"name": "Motor", "desc": "Aguanta 10 de calor más por nivel y enfría más al esperar."},
}
const DRILL_MAX := 5
const DRILL_COST := [3, 6, 10, 15, 22]  ## geodas por nivel

var items: Dictionary = {}  ## id -> cantidad
var drill: Dictionary = {}  ## pieza de DRILL -> nivel
var key_credit := 0         ## geodas de llave adelantadas (rescates en el nivel 2 de la Tierra)
var selene_main := 0        ## reflejos principales desbloqueados
var selene_night: Array = []  ## índices de SELENE_NIGHT conseguidos, en el orden en que llegaron
var seen_selene := 0        ## reflejos ya vistos en el taller
var selene_game_ed := -999999  ## edición de la Noche de Selene del minijuego "El reflejo"
var selene_game_done := 0       ## reflejos resueltos en esa edición
var selene_toast := -999    ## última edición de la Noche de Selene que ya se anunció
var layer_seen := 1         ## capa más honda ya anunciada (los avisos de historia salen una sola vez)
var briefed: Array = []     ## niveles cuyo encargo de la cuadrilla ya se vio (Briefing)
var junta: Array = []       ## cartas de la Junta ya recibidas (claves de JUNTA)
var elva_visits := 0        ## visitas al taller con Elva libre (elige su frase)
var brida: Array = []      ## piezas de la Brida ya forjadas (claves de BRIDA)
var cuts: Dictionary = {}     ## id de talla -> nivel (0..CUT_MAX)
var sockets: Array = ["", "", ""]  ## talla engarzada en cada hueco ("" = vacío)
var trips: Array = []       ## cuadrilla de expedición fuera: {member, hours, start, end, geodes}
var geode_bank := 0.0       ## geodas que han traído los liberados y aún no se han recogido
var geode_at := 0.0         ## hasta cuándo está contado geode_bank
var minerals: Array = []    ## minerales de la colección ya encontrados (claves de MINERALS)
var mineral_misses := 0     ## victorias seguidas sin mineral (para el seguro)
var moments: Array = []     ## momentos de historia ya mostrados con su animación (LoreMoment): "taller", "page3"…
var elva_freed := false     ## Gea cedió y Ferra liberó a Elva con la última llave (nivel 5 de la Tierra)
var crew: Dictionary = {}   ## id de CREW -> nivel (0..MAX_LEVEL)
var rescued := 0            ## Hundidos liberados
var seen_intro := false     ## ya vio la presentación de Ferra
var seen_pages := 0         ## páginas y objetos que ya vio (para el aviso "!" de la caseta)
var seen_items := 0


func _ready() -> void:
	load_state()


func count(id: String) -> int:
	return int(items.get(id, 0))


func add_item(id: String, amount := 1) -> void:
	if not ITEMS.has(id) or amount <= 0:
		return
	items[id] = count(id) + amount
	_save()
	item_granted.emit(id, amount)


# --- La cuadrilla -------------------------------------------------------------------

func level(member: String) -> int:
	return int(crew.get(member, 0))


func member_name(member: String) -> String:
	return tr(CREW.get(member, {}).get("name", member))


func member_desc(member: String) -> String:
	return tr(CREW.get(member, {}).get("desc", ""))


## Lo que cuesta el siguiente nivel ({} si ya está al máximo). Claves: "geodes" o ids de ITEMS.
func next_cost(member: String) -> Dictionary:
	var lv := level(member)
	if lv >= MAX_LEVEL:
		return {}
	var cost: Dictionary = LEVEL_COST[lv].duplicate()
	if cost.has("geodes"):
		cost.geodes = geode_discount(int(cost.geodes))
	return cost


func can_afford(cost: Dictionary) -> bool:
	if cost.is_empty():
		return false
	for k in cost:
		var have := Combat.geodes if k == "geodes" else count(k)
		if have < int(cost[k]):
			return false
	return true


func can_upgrade(member: String) -> bool:
	return is_open() and CREW.has(member) and can_afford(next_cost(member))


func upgrade(member: String) -> bool:
	if not can_upgrade(member):
		return false
	_pay(next_cost(member))
	crew[member] = level(member) + 1
	_save()
	Game.refresh_bonuses()
	return true


func _pay(cost: Dictionary) -> void:
	for k in cost:
		if k == "geodes":
			Combat.geodes -= int(cost[k])
			Combat.changed.emit()
		else:
			items[k] = count(k) - int(cost[k])
	if cost.has("geodes"):
		Saves.save_game()  # las geodas viven en la partida: que no se pueda pagar y no descontarlas


## Multiplicador de producción de un generador por la cuadrilla.
func generator_multiplier(gen_id: String) -> float:
	var m := 1.0
	for member in CREW:
		if CREW[member].gens.has(gen_id):
			m *= pow(float(CREW[member].mult), level(member))
	return m


func expedition_power_multiplier() -> float:
	return 1.0 + FERRA_POWER * level("ferra")


func extra_shields() -> int:
	return int(level("ferra") >= 3) + int(level("ferra") >= 5)


# --- Los Hundidos --------------------------------------------------------------------

# --- La perforadora --------------------------------------------------------------------

func drill_level(part: String) -> int:
	return int(drill.get(part, 0))


func drill_cost(part: String) -> int:
	var lv := drill_level(part)
	return 0 if lv >= DRILL_MAX else geode_discount(DRILL_COST[lv])


func can_upgrade_drill(part: String) -> bool:
	return DRILL.has(part) and drill_level(part) < DRILL_MAX and Combat.geodes >= drill_cost(part)


func upgrade_drill(part: String) -> bool:
	if not can_upgrade_drill(part):
		return false
	_pay({"geodes": drill_cost(part)})
	drill[part] = drill_level(part) + 1
	_save()
	Combat.changed.emit()
	return true


func drill_dig_mult() -> float:
	return 1.0 + 0.15 * drill_level("broca")


func drill_move_mult() -> float:  ## multiplica el tiempo por casilla (menos = más rápido)
	return 1.0 / (1.0 + 0.08 * drill_level("motor"))


func drill_shields() -> int:
	return int(drill_level("blindaje") >= 2) + int(drill_level("blindaje") >= 4)


func drill_hearts() -> int:
	return int(drill_level("blindaje") >= 5)


# --- Los Hundidos (llaves) ---------------------------------------------------------------

func keys_unlocked() -> bool:
	return pages_unlocked() >= KEY_PAGE


func key_cost() -> int:
	return geode_discount(KEY_AFTER_GEA if elva_freed else KEY_BASE + KEY_STEP * rescued)


## Lo que de verdad pagas por la próxima llave: el coste menos las geodas adelantadas en el nivel 2.
func key_price() -> int:
	return maxi(0, key_cost() - key_credit)


func can_rescue() -> bool:
	return keys_unlocked() and rescued < SUNKEN_MAX and Combat.geodes >= key_price()


func add_key_credit(n: int) -> void:
	if n > 0:
		key_credit += n
		_save()


## Forja una llave y libera al siguiente Hundido. Devuelve su índice (-1 si no se pudo).
func rescue() -> int:
	if not can_rescue():
		return -1
	var cost := key_cost()
	_pay({"geodes": key_price()})
	key_credit = maxi(0, key_credit - cost)
	_free(1)
	return rescued - 1


## Libera a 'n' Hundidos (sin cobrar: eso lo hace quien llama). Devuelve cuántos.
func _free(n: int) -> int:
	_accrue_geodes()  # lo que trajeron los que ya estaban, con el ritmo de antes
	n = mini(n, SUNKEN_MAX - rescued)
	for k in n:
		rescued += 1
		sunken_freed.emit(rescued - 1)
	_save()
	Game.refresh_bonuses()
	return n


## La llave maestra (después de Gea, con MASTER_AT liberados): libera a varios a la vez.
func can_master() -> bool:
	return elva_freed and rescued >= MASTER_AT and rescued < SUNKEN_MAX and Combat.geodes >= master_cost()


func master_cost() -> int:
	return geode_discount(MASTER_COST)


func rescue_master() -> int:
	if not can_master():
		return 0
	_pay({"geodes": master_cost()})
	return _free(MASTER_FREES)


## Hundidos encontrados en una expedición después de Gea: se liberan allí mismo.
func free_found(n: int) -> int:
	if not elva_freed or n <= 0:
		return 0
	return _free(n)


# --- Las geodas que traen los liberados -------------------------------------------------

func _accrue_geodes() -> void:
	var now := Saves.now()
	if geode_at <= 0.0 or now < geode_at:
		geode_at = now
		return
	var cap := rescued * GEODES_PER_SUNKEN_DAY * GEODE_BANK_DAYS
	geode_bank = minf(cap, geode_bank + rescued * GEODES_PER_SUNKEN_DAY * (now - geode_at) / 86400.0)
	geode_at = now


## Geodas listas para recoger en el taller.
func pending_geodes() -> int:
	_accrue_geodes()
	return int(geode_bank)


func collect_geodes() -> int:
	var n := pending_geodes()
	if n <= 0:
		return 0
	geode_bank -= n
	Combat.geodes += n
	Combat.changed.emit()
	_save()
	Saves.save_game()
	return n


# --- La cuadrilla de expedición ------------------------------------------------------

## Se abre al superar la primera expedición: ya saben el camino.
func trips_unlocked() -> bool:
	return is_open() and not Combat.completed.is_empty()


func trip_slots() -> int:
	var n := 0
	for at: int in TRIP_SLOT_AT:
		if rescued >= at:
			n += 1
	return n


func is_away(member: String) -> bool:
	return trips.any(func(t): return t.member == member)


func trip_geodes(member: String, hours: int) -> int:
	return int(TRIP_GEODES.get(hours, 0)) + roundi(level(member) * hours / 8.0)


func can_send(member: String, hours: int) -> bool:
	return trips_unlocked() and CREW.has(member) and TRIP_GEODES.has(hours) and not is_away(member) 		and trips.size() < trip_slots()


func send_trip(member: String, hours: int) -> bool:
	if not can_send(member, hours):
		return false
	var now := Saves.now()
	trips.append({"member": member, "hours": hours, "start": now, "end": now + hours * 3600.0,
		"geodes": trip_geodes(member, hours)})
	_save()
	return true


func trip_left(t: Dictionary) -> float:
	return maxf(0.0, float(t.end) - Saves.now())


func trips_ready() -> int:
	return trips.filter(func(t): return trip_left(t) <= 0.0).size()


## Cobra las salidas que ya han vuelto. Devuelve las geodas.
func collect_trips() -> int:
	var n := 0
	var away: Array = []
	for t in trips:
		if trip_left(t) <= 0.0:
			n += int(t.geodes)
		else:
			away.append(t)
	if away.size() == trips.size():
		return 0
	trips = away
	Combat.geodes += n
	Combat.changed.emit()
	_save()
	Saves.save_game()
	return n


## Cuándo vuelve la próxima salida (segundos; -1 si no hay ninguna fuera).
func next_trip_in() -> float:
	var best := -1.0
	for t in trips:
		var left := trip_left(t)
		if left > 0.0 and (best < 0.0 or left < best):
			best = left
	return best


## Nombre corto del miembro ("Bram"), sin su oficio, en cualquier idioma.
func member_short(member: String) -> String:
	var full := member_name(member)
	for sep in [",", "，", "（", "(", "、"]:
		full = full.split(sep)[0]
	return full.strip_edges()


## El objetivo grande de ahora en la Tierra, tal como lo cuenta Ferra ("" si no hay ninguno claro).
func current_goal() -> String:
	if elva_freed:
		return ""
	if not keys_unlocked():
		return tr("Lo siguiente: el diario de Elva (página %d) dirá quiénes son los Hundidos. Cada reliquia trae una página: te faltan %d.") % [
			KEY_PAGE, KEY_PAGE - pages_unlocked()]
	if rescued < Combat.GEA_RESCUES:
		return tr("Lo siguiente: liberar a %d Hundidos para abrir la cámara de Gea (llevas %d). Cada llave se paga con geodas.") % [
			Combat.GEA_RESCUES, rescued]
	if not Combat.completed.has(5):
		return tr("Ya tienes %d liberados: la cámara de Gea está abierta. Baja por la Grieta hasta el nivel 5.") % rescued
	return ""


## Geodas que faltan para la próxima llave (0 si ya se puede forjar).
func geodes_for_key() -> int:
	return maxi(0, key_price() - Combat.geodes)


## Dónde conseguir geodas AHORA, según la partida (los consejos de Ferra en el taller y en la guía).
## Lo más rentable primero; solo sale lo que se puede hacer.
func geode_tips() -> PackedStringArray:
	var tips := PackedStringArray()
	var pend := pending_geodes()
	if pend > 0:
		tips.append(tr("Recoge las %d geodas que han traído los liberados.") % pend)
	if selene_game_left() > 0:
		tips.append(tr("Luna llena: resuelve los reflejos del charco de plata (+%d geodas cada uno).") % SELENE_PUZZLE_GEODES)
	if Selene.is_night(Saves.now()):
		tips.append(tr("Esta noche las geodas de las expediciones valen el doble."))
	var veins := PackedStringArray()
	for lv: int in [1, 2, 3, 4]:
		if Combat.is_playable(lv) and Combat.vein_bonus(lv) > 0:
			veins.append(tr("nivel %d (+%d)") % [lv, Combat.vein_bonus(lv)])
	if not veins.is_empty():
		tips.append(tr("Veta nueva sin cobrar en esta mina: %s. La primera victoria en cada uno da geodas de más.") % ", ".join(veins))
	if Combat.is_playable(3):
		tips.append(tr("Nivel 3, lluvia de cristal: es el que más geodas tiene. Llega al fondo con 8 y te regalo 5 más."))
	if Combat.is_playable(2) and not elva_freed:
		tips.append(tr("Nivel 2, cavernas: cada jaula de raíces que rompes adelanta %d geodas de la próxima llave.") % DescentRun.CAGE_CREDIT)
	for lv: int in [3, 2, 1]:  # ya superados, pero esta mina aún no ha llegado a su capa
		if Combat.completed.has(lv) and not Combat.is_unlocked(lv):
			tips.append(tr("Las expediciones se vuelven a abrir cuando esta mina llega a su capa: compra generadores más hondos."))
			break
	if trips_ready() > 0:
		tips.append(tr("Tu cuadrilla ha vuelto de expedición: recoge sus geodas en el tablón del barracón o en la Grieta."))
	elif trips_unlocked() and trips.size() < trip_slots():
		tips.append(tr("Manda a alguien de la cuadrilla de expedición desde el barracón o la Grieta: vuelve con geodas aunque no juegues."))
	if rescued > 0 and pend <= 0:
		tips.append(tr("Cada liberado te trae 1 geoda al día: recógelas en el barracón."))
	if Combat.is_playable(1) and tips.size() < 2:
		tips.append(tr("Cualquier expedición da geodas: búscalas en la roca (brillan en azul)."))
	return tips


func sunken_name(i: int) -> String:
	return tr(SUNKEN[i].name) if i < SUNKEN.size() else tr("Excavador n.º %d de la primera expedición") % (i + 1)


func sunken_line(i: int) -> String:
	return tr(SUNKEN[i].line) if i < SUNKEN.size() else tr("Vuelve a ver el cielo después de trescientos años.")


## +2% por cada Hundido liberado y +10% por Elva (la capitana enseña a toda la mina).
const ELVA_BONUS := 0.1

func sunken_multiplier() -> float:
	return 1.0 + SUNKEN_BONUS * rescued + (ELVA_BONUS if elva_freed else 0.0)


# --- Tallas del pico (Hundidos) --------------------------------------------------------

func cut_index(id: String) -> int:
	for i in CUTS.size():
		if CUTS[i].id == id:
			return i
	return -1


func cut_level(id: String) -> int:
	return int(cuts.get(id, 0))


## La talla de un Hundido se puede hacer cuando está libre.
func cut_available(i: int) -> bool:
	return i >= 0 and i < CUTS.size() and rescued > i


func sockets_open() -> int:
	return SOCKET_AT.filter(func(n): return rescued >= n).size()


func is_socketed(id: String) -> bool:
	return id != "" and sockets.slice(0, sockets_open()).has(id)


## Nivel que hace efecto: el de la talla si está engarzada; si no, 0.
func cut_active(id: String) -> int:
	return cut_level(id) if is_socketed(id) else 0


func cut_price(id: String) -> Dictionary:
	var lv := cut_level(id)
	return {} if lv >= CUT_MAX else {"gems": CUT_GEMS[lv], "geodes": CUT_GEODES[lv]}


func can_cut(id: String) -> bool:
	var price := cut_price(id)
	return cut_available(cut_index(id)) and not price.is_empty() \
		and Shop.gems >= int(price.gems) and Combat.geodes >= int(price.geodes)


## Sube un nivel la talla (gemas + geodas). El Hundido cuenta el capítulo de ese nivel.
## La primera vez se engarza sola si queda un hueco libre.
func upgrade_cut(id: String) -> bool:
	if not can_cut(id):
		return false
	var price := cut_price(id)
	if not Shop.spend_gems(int(price.gems)):
		return false
	_pay({"geodes": int(price.geodes)})
	cuts[id] = cut_level(id) + 1
	if not sockets.has(id):
		for k in sockets_open():
			if sockets[k] == "":
				sockets[k] = id
				break
	_save()
	Game.refresh_bonuses()
	chapter_unlocked.emit(cut_index(id), cut_level(id) - 1)
	return true


## Engarza la talla en el hueco 'slot' (si ya estaba en otro, se mueve). id "" = vaciar el hueco.
func socket(slot: int, id: String) -> bool:
	if slot < 0 or slot >= sockets_open():
		return false
	if id != "" and (cut_level(id) == 0 or not cut_available(cut_index(id))):
		return false
	if id != "" and sockets.has(id):
		sockets[sockets.find(id)] = ""
	sockets[slot] = id
	_save()
	Game.refresh_bonuses()
	return true


func cut_name(i: int) -> String:
	return tr(CUTS[i].name)


func cut_effect(i: int, lv: int) -> String:
	var c: Dictionary = CUTS[i]
	if c.id == "aviso":
		return tr(c.effect) % aviso_shields(lv)
	return tr(c.effect) % (int(c.step) * lv)


func cut_color(i: int) -> Color:
	return Color(CUTS[i].color)


## Capítulos que ya ha contado el Hundido 'i' (uno por nivel de su talla).
func chapters_told(i: int) -> int:
	return cut_level(CUTS[i].id) if i >= 0 and i < CUTS.size() else 0


func chapter_title(i: int, n: int) -> String:
	return tr(CHAPTERS[i][n][0])


func chapter_text(i: int, n: int) -> String:
	return tr(CHAPTERS[i][n][1])


## Talla de aviso: un escudo cada dos niveles (1, 1, 2, 2, 3).
static func aviso_shields(lv: int) -> int:
	return (lv + 1) / 2 if lv > 0 else 0


## Efectos de las tallas engarzadas (los consulta quien los aplica).
func click_bonus() -> float:
	return 1.0 + 0.25 * cut_active("golpe")


func production_bonus() -> float:
	return 1.0 + 0.05 * cut_active("canto")


func offline_bonus() -> float:
	return 0.06 * cut_active("sustento")


func find_interval_mult() -> float:
	return 1.0 - 0.10 * cut_active("farol")


func geode_discount(geodes: int) -> int:
	return int(ceil(geodes * (1.0 - 0.08 * cut_active("forja"))))


func cut_shields() -> int:
	return aviso_shields(cut_active("aviso"))


## Talla de rumbo (Irene, la cartógrafa): cuando ya no quedan minerales por encontrar en ese
## nivel, sabe dónde están las vetas: +1 geoda por nivel de la talla en cada victoria.
# --- La Brida de Elva ------------------------------------------------------------------

## El plano aparece con el primer mineral (Ada lo reconoce en el taller).
func brida_plan_known() -> bool:
	return not minerals.is_empty() or not brida.is_empty()


func brida_ready(id: String) -> bool:
	return BRIDA.has(id) and not brida.has(id) and minerals.size() >= MINERALS.size()


func can_forge_brida(id: String) -> bool:
	return brida_ready(id) and Combat.geodes >= geode_discount(int(BRIDA[id].cost))


func brida_cost(id: String) -> int:
	return geode_discount(int(BRIDA[id].cost))


func forge_brida(id: String) -> bool:
	if not can_forge_brida(id):
		return false
	_pay({"geodes": brida_cost(id)})
	brida.append(id)
	_save()
	Game.refresh_bonuses()
	brida_forged.emit(id)
	return true


func brida_multiplier() -> float:
	return 1.0 + BRIDA_BONUS * brida.size()


func brida_name(id: String) -> String:
	return tr(BRIDA[id].name)


func brida_desc(id: String) -> String:
	return tr(BRIDA[id].desc)


func rumbo_geodes(level: int, won: bool) -> int:
	return cut_active("rumbo") if won and minerals_missing(level).is_empty() else 0


func boost_hours_mult() -> float:
	return 1.0 + 0.10 * cut_active("vigia")


# --- Reliquias con nombre y colección de minerales -------------------------------------

func relic_name(i: int) -> String:
	return tr(RELICS[i].name) if i < RELICS.size() else tr("Fragmento de la primera expedición")


func relic_desc(i: int) -> String:
	return tr(RELICS[i].desc) if i < RELICS.size() else ""


func mineral_name(id: String) -> String:
	return tr(MINERALS[id].name) if MINERALS.has(id) else id


## +1% por mineral y +5% más con la colección completa.
func collection_multiplier() -> float:
	var m := 1.0 + MINERAL_BONUS * minerals.size()
	if minerals.size() >= MINERALS.size():
		m += COLLECTION_BONUS
	return m


## Minerales de un nivel que aún faltan.
func minerals_missing(level: int) -> Array:
	return MINERALS.keys().filter(func(id): return int(MINERALS[id].level) == level and not minerals.has(id))


## Al ganar una expedición: quizá un mineral nuevo para la colección ("" si no). roll < 0 = al azar.
func roll_mineral(level: int, won: bool, roll := -1.0) -> String:
	var missing := minerals_missing(level)
	if not won or missing.is_empty():
		return ""
	if roll < 0.0:
		roll = randf()
	var chance := MINERAL_CHANCE + 0.06 * cut_active("rumbo")
	if roll >= chance and mineral_misses < MINERAL_PITY:
		mineral_misses += 1
		_save()
		return ""
	mineral_misses = 0
	var pick := mini(int(roll / chance * missing.size()), missing.size() - 1) if roll < chance else 0
	var id: String = missing[pick]
	minerals.append(id)
	_save()
	Game.refresh_bonuses()
	return id


# --- Selene ---------------------------------------------------------------------------

## Condición de cada reflejo principal: 1) abrir la capa de magma; 2) liberar a Elva.
func _selene_main_unlocked() -> int:
	var n := 0
	if Game.mine_depth() >= 4 or elva_freed:
		n = 1
	if elva_freed:
		n = 2
	return n


## Comprueba si llega un reflejo nuevo (por progreso o por la Noche de Selene). true si hubo alguno.
func check_selene() -> bool:
	var changed_any := false
	var main := maxi(selene_main, _selene_main_unlocked())
	if main != selene_main:
		selene_main = main
		changed_any = true
	# El recuerdo de la Noche de Selene ya no llega solo: se gana resolviendo "El reflejo"
	# (solve_selene_puzzle). Si una noche no se juega, ese recuerdo vuelve en otra edición.
	if changed_any:
		_save()
	return changed_any


# --- "El reflejo": el minijuego de la Noche de Selene ----------------------------------

const SELENE_PUZZLES := 3        ## reflejos por noche
const SELENE_PUZZLE_GEODES := 3  ## geodas por reflejo resuelto


## Reflejos que quedan esta noche (0 si no es Noche de Selene).
func selene_game_left() -> int:
	var now := Saves.now()
	if not Selene.is_night(now):
		return 0
	return SELENE_PUZZLES - (selene_game_done if Selene.edition(now) == selene_game_ed else 0)


## Reflejos resueltos esta noche.
func selene_game_solved() -> int:
	return SELENE_PUZZLES - selene_game_left() if Selene.is_night(Saves.now()) else 0


## El recuerdo que muestra el reflejo de esta noche (rota con cada luna llena).
func selene_night_index() -> int:
	return posmod(Selene.edition(Saves.now()), SELENE_NIGHT.size())


## Un reflejo resuelto: geodas y, con el último de la noche, el recuerdo de Selene.
## Devuelve {} si no quedaba ninguno; si no, {"geodes": n, "memory": bool}.
func solve_selene_puzzle() -> Dictionary:
	if selene_game_left() <= 0:
		return {}
	var ed := Selene.edition(Saves.now())
	if ed != selene_game_ed:
		selene_game_ed = ed
		selene_game_done = 0
	selene_game_done += 1
	Combat.geodes += SELENE_PUZZLE_GEODES
	Combat.changed.emit()
	var memory := false
	if selene_game_done >= SELENE_PUZZLES:
		var i := selene_night_index()
		if not selene_night.has(i):
			selene_night.append(i)
			memory = true
	_save()
	Saves.save_game()
	return {"geodes": SELENE_PUZZLE_GEODES, "memory": memory}


func selene_count() -> int:
	return selene_main + selene_night.size()


## Todos los reflejos conseguidos, ya traducidos: primero los principales.
func selene_memories() -> Array:
	var out := []
	for i in selene_main:
		out.append(tr(SELENE_MAIN[i]))
	for i in selene_night:
		out.append(tr(SELENE_NIGHT[i]))
	return out


## La pantalla principal anuncia cada Noche de Selene una sola vez. true = toca anunciarla ahora.
func take_selene_toast() -> bool:
	var now := Saves.now()
	if not Selene.is_night(now) or selene_toast == Selene.edition(now):
		return false
	selene_toast = Selene.edition(now)
	_save()
	return true


## Avisos de historia al abrir cada capa de la mina por primera vez (docs/lore.md → Las capas).
## Devuelve las capas nuevas que hay que anunciar ahora (una sola vez por cuenta): [[título, texto, capa], ...].
func take_layer_news(depth: int) -> Array:
	var out := []
	while layer_seen < depth and layer_seen < 4:
		layer_seen += 1
		match layer_seen:
			2: out.append([tr("Capa de roca"), tr("Picos rotos y cascos con el emblema de la Orden: alguien cavó aquí antes."), 2])
			3: out.append([tr("Capa de cristal"), tr("Las gemas brillan con una luz cálida: es luz del Sol antiguo, atrapada en la roca."), 3])
			4: out.append([tr("Capa de magma"), tr("El calor sube aunque el Sol se apague: ahí abajo duerme una Brasa."), 4])
	if not out.is_empty():
		_save()
	return out


## Si toca, entrega la carta de la Junta de este planeta (y su material). Devuelve el texto o "".
func take_junta_letter(depth: int) -> String:
	for id in JUNTA:
		var letter: Dictionary = JUNTA[id]
		if junta.has(id) or depth < int(letter.depth):
			continue
		junta.append(id)
		for item in letter.items:
			add_item(item, int(letter.items[item]))
		_save()
		return tr(letter.text)
	return ""


## Marca un momento de historia como mostrado. true = era nuevo (hay que mostrarlo ahora).
func take_moment(id: String) -> bool:
	if moments.has(id):
		return false
	moments.append(id)
	_save()
	return true


## Momentos de historia pendientes de animar, en orden: [tipo, dato]. Quedan marcados como vistos.
##   ["taller", 0]  Ferra abre el taller (con la primera página del diario)
##   ["page", i]    una página nueva del diario de Elva
##   ["selene", t]  un reflejo nuevo de Selene (texto ya traducido)
func take_lore_moments() -> Array:
	var out := []
	if is_open() and take_moment("taller"):
		out.append(["taller", 0])
		take_moment("page0")
	for i in range(1, pages_unlocked()):
		if take_moment("page%d" % i):
			out.append(["page", i])
	for i in selene_main:
		if take_moment("selene_main%d" % i):
			out.append(["selene", tr(SELENE_MAIN[i])])
	for i in selene_night:
		if take_moment("selene_night%d" % i):
			out.append(["selene", tr(SELENE_NIGHT[i])])
	if brida_plan_known() and take_moment("brida_plano"):
		out.append(["brida", 0])
	for m in CROWD_AT:
		if rescued >= m and take_moment("crowd%d" % m):
			out.append(["crowd", m])
	if rescued >= SUNKEN_MAX and elva_freed and take_moment("tierra_final"):
		out.append(["final", 0])
	return out


## La frase de Elva en esta visita al taller ("" si aún no está libre). Avanza una cada vez.
func take_elva_line() -> String:
	if not elva_freed:
		return ""
	var line := tr(ELVA_LINES[elva_visits % ELVA_LINES.size()])
	elva_visits += 1
	_save()
	return line


func free_elva() -> void:
	if elva_freed:
		return
	elva_freed = true
	check_selene()
	_save()
	Game.refresh_bonuses()


# --- Objetos -------------------------------------------------------------------------

func item_name(id: String) -> String:
	return tr(ITEMS.get(id, {}).get("name", id))


func item_desc(id: String) -> String:
	return tr(ITEMS.get(id, {}).get("desc", ""))


## Ferra abre el taller con el primer objeto especial o la primera reliquia.
func is_open() -> bool:
	return total_items() > 0 or Game.relics > 0


func total_items() -> int:
	var n := 0
	for id in items:
		n += int(items[id])
	return n


func pages_unlocked() -> int:
	return mini(PAGES.size(), 1 + Game.relics) if is_open() else 0


## Hay algo nuevo que ver en el taller (la caseta muestra un "!").
func has_news() -> bool:
	return is_open() and (not seen_intro or pages_unlocked() > seen_pages or total_items() > seen_items
		or selene_count() > seen_selene or pending_geodes() >= 1)


func mark_seen() -> void:
	seen_intro = true
	seen_pages = pages_unlocked()
	seen_items = total_items()
	seen_selene = selene_count()
	_save()


func save_now() -> void:
	_save()


func _path() -> String:
	return Saves.save_dir.path_join(FILE)


func load_state() -> void:
	items = {}
	crew = {}
	drill = {}
	key_credit = 0
	rescued = 0
	selene_main = 0
	selene_night = []
	seen_selene = 0
	selene_toast = -999
	selene_game_ed = -999999
	selene_game_done = 0
	layer_seen = 1
	briefed = []
	junta = []
	elva_visits = 0
	minerals = []
	mineral_misses = 0
	cuts = {}
	sockets = ["", "", ""]
	brida = []
	geode_bank = 0.0
	geode_at = 0.0
	trips = []
	moments = []
	elva_freed = false
	seen_intro = false
	seen_pages = 0
	seen_items = 0
	if FileAccess.file_exists(_path()):
		var data = JSON.parse_string(FileAccess.get_file_as_string(_path()))
		if data is Dictionary:
			for k in data.get("items", {}):
				items[k] = int(data.items[k])
			for k in data.get("crew", {}):
				if CREW.has(k):
					crew[k] = clampi(int(data.crew[k]), 0, MAX_LEVEL)
			rescued = clampi(int(data.get("rescued", 0)), 0, SUNKEN_MAX)
			for k in data.get("drill", {}):
				if DRILL.has(k):
					drill[k] = clampi(int(data.drill[k]), 0, DRILL_MAX)
			key_credit = maxi(0, int(data.get("key_credit", 0)))
			var sel: Dictionary = data.get("selene", {})
			selene_main = clampi(int(sel.get("main", 0)), 0, SELENE_MAIN.size())
			for i in sel.get("night", []):
				if int(i) >= 0 and int(i) < SELENE_NIGHT.size() and not selene_night.has(int(i)):
					selene_night.append(int(i))
			seen_selene = int(sel.get("seen", 0))
			selene_toast = int(sel.get("toast", -999))
			selene_game_ed = int(sel.get("game_ed", -999999))
			selene_game_done = int(sel.get("game_done", 0))
			elva_freed = bool(data.get("elva", false))
			layer_seen = clampi(int(data.get("layer_seen", 1)), 1, 4)
			for n in data.get("briefed", []):
				briefed.append(int(n))
			for id in data.get("junta", []):
				if JUNTA.has(id):
					junta.append(id)
			elva_visits = maxi(0, int(data.get("elva_visits", 0)))
			for id in data.get("minerals", []):
				if MINERALS.has(id) and not minerals.has(id):
					minerals.append(id)
			mineral_misses = maxi(0, int(data.get("mineral_misses", 0)))
			for c in CUTS:
				if data.get("cuts", {}).has(c.id):
					cuts[c.id] = clampi(int(data.cuts[c.id]), 0, CUT_MAX)
			geode_bank = maxf(0.0, float(data.get("geode_bank", 0.0)))
			geode_at = float(data.get("geode_at", 0.0))
			for tr_data in data.get("trips", []):
				if tr_data is Dictionary and CREW.has(str(tr_data.get("member", ""))):
					trips.append({"member": str(tr_data.member), "hours": int(tr_data.get("hours", 2)),
						"start": float(tr_data.get("start", 0.0)), "end": float(tr_data.get("end", 0.0)),
						"geodes": maxi(0, int(tr_data.get("geodes", 0)))})
			for id in data.get("brida", []):
				if BRIDA.has(id) and not brida.has(id):
					brida.append(id)
			var saved_sockets: Array = data.get("sockets", [])
			for k in mini(saved_sockets.size(), 3):
				var sid := str(saved_sockets[k])
				sockets[k] = sid if cut_index(sid) >= 0 and not sockets.has(sid) else ""
			var seen: Dictionary = data.get("seen", {})
			seen_intro = bool(seen.get("intro", false))
			seen_pages = int(seen.get("pages", 0))
			seen_items = int(seen.get("items", 0))
			if data.has("moments"):
				moments = Array(data.moments)
			else:  # partida de antes de las animaciones: lo que ya vio en el taller no se repite
				if seen_intro:
					moments.append("taller")
					moments.append("page0")
				for i in seen_pages:
					moments.append("page%d" % i)
				var shown := 0
				for i in selene_main:
					if shown < seen_selene:
						moments.append("selene_main%d" % i)
						shown += 1
				for i in selene_night:
					if shown < seen_selene:
						moments.append("selene_night%d" % i)
						shown += 1
	Game.refresh_bonuses()
	changed.emit()


func _save() -> void:
	DirAccess.make_dir_recursive_absolute(Saves.save_dir)
	var f := FileAccess.open(_path(), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"items": items, "crew": crew, "rescued": rescued, "elva": elva_freed, "layer_seen": layer_seen, "briefed": briefed,
			"drill": drill, "key_credit": key_credit, "junta": junta, "elva_visits": elva_visits, "moments": moments,
			"minerals": minerals, "mineral_misses": mineral_misses, "cuts": cuts, "sockets": sockets, "brida": brida, "geode_bank": geode_bank, "geode_at": geode_at, "trips": trips,
			"selene": {"main": selene_main, "night": selene_night, "seen": seen_selene, "toast": selene_toast,
				"game_ed": selene_game_ed, "game_done": selene_game_done},
			"seen": {"intro": seen_intro, "pages": seen_pages, "items": seen_items}}))
	changed.emit()
