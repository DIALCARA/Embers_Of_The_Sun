# Embers of the Sun — diseño del juego (borrador)

> Estado: borrador para discutir. Nada de esto está implementado todavía salvo la mina idle.

## La idea en una frase

Una mina idle donde te **fortaleces**, y esa fuerza la usas en **misiones de acción** por todo el sistema solar para recuperar el fuego del Sol.

## Bucle de juego

```
 MINA (idle)  ──oro, equipo, mejoras──►  MISIONES (acción, con vidas)
     ▲                                          │
     └──── botín, reliquias, Brasas ◄───────────┘
```

- **La mina** (lo que ya existe): produce oro aunque no juegues. Ahí compras generadores y mejoras, y forjas equipo.
- **Las misiones** (lo nuevo): niveles de acción con vidas. Lo que hayas fortalecido en la mina se traduce en estadísticas: potencia, armadura, vidas, etc.
- **El botín** de las misiones vuelve a la mina en forma de recursos raros, reliquias y desbloqueos. Así cada parte alimenta a la otra.

## Estructura: el sistema solar

- **Cada planeta tiene 5 niveles**, y cada uno tiene su propia temática visual:

| Nivel | Tipo |
|---|---|
| 1 | **Descenso arcade**: bajar excavando con un dedo, esquivar y romper |
| 2 | **Combate RPG**: tu cuadrilla contra criaturas, activando habilidades |
| 3 | **Defensa de la mina**: oleadas que suben desde abajo; colocas defensas |
| 4 | **Roguelite por salas**: caminos, mejoras temporales y riesgo |
| 5 | **Jefe**: una mazmorra con un guardián inspirado en la mitología del planeta |

- **Las lunas son contenido extra** que se definirá más adelante. Por ejemplo, Fobos y Deimos, los "perros" de Marte.

## Lore (borrador)

> La versión completa y al día está en [lore.md](lore.md). Este resumen es el original.

**El Sol se apaga.** Hace generaciones que cada invierno dura más. La superficie de la Tierra se cubre de escarcha y el cielo se queda en un crepúsculo rojo permanente.

La **Orden de los Excavadores** guarda una leyenda: el fuego del Sol no nació en el Sol. Los dioses antiguos lo partieron en **Brasas** y escondieron una en el núcleo de cada planeta, con un **guardián** encargado de custodiarla. Si se reúnen todas, el Sol volverá a arder.

Tú diriges una cuadrilla de la Orden. Empiezas cavando en tu propio planeta y acabas recorriendo todo el sistema solar.

**Misterios para ir revelando con la profundidad:**
- **¿Qué son las criaturas de las profundidades?** Llevan cascos y herramientas parecidos a los de la Orden… ¿es una expedición anterior que no volvió?
- **¿Por qué los dioses escondieron las Brasas?** ¿Para protegerlas… o para mantener **dormido** algo que vive dentro del Sol?
- **¿Quién apagó el Sol?** Y ¿por qué la Orden lleva siglos sin intentar esto?

### Planetas y guardianes (propuesta de orden)

| # | Planeta | Guardián | Idea del combate |
|---|---|---|---|
| 1 | Tierra | **Gea**, la madre titánica | La propia tierra se alza: un gólem de raíces y roca |
| 2 | Marte | **Marte**, dios de la guerra | Un autómata guerrero con lanza y sus dos perros, Fobos y Deimos |
| 3 | Júpiter | **Júpiter**, señor del rayo | Una tormenta viva; la Gran Mancha Roja es su ojo |
| 4 | Saturno | **Saturno**, señor de la Edad de Oro | Ralentiza y repite el tiempo; sus anillos cortan como una guadaña |
| 5 | Urano | **Urano**, el cielo primordial | Gravedad invertida (el planeta gira "de lado") |
| 6 | Neptuno | **Neptuno**, señor de los mares | Mareas y lluvia de diamantes (en Neptuno llueven diamantes de verdad) |
| 7 | Venus | **Venus**, la belleza que envenena | Ilusiones, espejismos y nubes ácidas |
| 8 | Mercurio | **Mercurio**, el mensajero | Velocidad extrema; una cara de fuego y otra de hielo |
| ★ | **El Sol** | ¿? | El final: qué hay dentro del Sol |

**Por qué este orden:** se empieza en casa y se viaja hacia fuera. Venus y Mercurio quedan para el final porque, al estar junto al Sol, son los más calientes y necesitan el mejor equipo.

**Encaje con lo que ya existe:**
- Cada planeta puede ser un **tema** del motor, con su propia mina, generadores y colores. La arquitectura actual de temas JSON ya sirve para esto.
- El prestige "Volver a la superficie" ya encaja con la historia.

## Combate (decidido 2026-11-24)

- **Vidas: las dos cosas.**
  - **Corazones dentro de cada nivel:** si los pierdes todos, sales del nivel.
  - **Intentos para entrar a los niveles:** se recargan con el tiempo, y también con un anuncio o con el VIP.
- **Desbloqueo por profundidad:** cada nivel se abre al llegar a cierta capa en la mina. El jefe se abre con la capa de magma, donde ya duerme el guardián.
- **Puente mina → combate** (propuesta):
  - Los generadores dan **potencia**.
  - Las mejoras dan **armadura**.
  - Las reliquias dan **corazones extra**.
  - El botín del combate (minerales raros) desbloquea mejoras de la mina que no se pueden comprar con oro.
- **Regla visual:**
  - Escenario y enemigos llevan el estilo del planeta.
  - Tu cuadrilla, la interfaz y los avisos de peligro van sin filtro.

### Tierra: los 5 niveles

**Hecho (2026-11-27).** Para terminar la Tierra, los niveles 2 a 4 se hicieron como **variantes del descenso** (`DescentRun.CONFIG`), cada una con su peligro propio, y el 5 es un combate de jefe nuevo (`GeaRun`/`GeaLevel`):

| Nivel | Nombre | Se abre con | Lo que lo hace distinto |
|---|---|---|---|
| 1 | Descenso | Capa de roca | Raíces vivas y derrumbes (160 m) |
| 2 | Cavernas de los Hundidos | Capa de cristal | Los Hundidos patrullan galerías. **Objetivo:** Hundidos atrapados en jaulas de raíz; perforarlas los libera y adelanta 3 geodas de la próxima llave del taller (180 m) |
| 3 | Vetas de cristal | Capa de cristal | Caen cristales y hay muchas más geodas. **Objetivo:** el encargo de Ferra (llegar con 8 geodas da +5); si un cristal te golpea, rompe la última geoda (200 m) |
| 4 | Río de magma | Capa de magma | Magma que quema y más Hundidos. **Objetivo:** ríos de magma horizontales que van y vienen; hay que cruzarlos por el hueco (200 m) |
| 5 | La cámara de Gea | Capa de magma **y 10 Hundidos liberados** | Jefe: no se le hace daño; se gana **rescatando a 6 Hundidos** de jaulas de raíz mientras ella ataca (raíces, temblores y brazos), en 3 fases |

- **Rediseño por turnos (2026-12-07):** el descenso arcade (bajar solo, desviarse con el dedo) se cambió porque llegar a los bordes costaba, iba demasiado rápido y los 4 niveles se sentían iguales. Ahora cada nivel es un **mapa de rutas** (3-4 pasos con 2-3 salas a elegir: geodas, veta de oro, derrumbe, fragua, jaula; al final la cámara) y cada sala es una **cuadrícula de 7x9 por turnos**: tocas junto a la excavadora y cava o se mueve; nada se mueve hasta que tocas. El **calor** une todo: cada golpe calienta (la roca más), esperar o moverse por el túnel enfría, pasarse cuesta un corazón y una geoda cavada muy caliente se agrieta. Peligro propio de cada nivel (todos avisan con un número de turnos): 1 raíces que te persiguen; 2 Hundidos que patrullan galerías y jaulas; 3 cristales que caen por una columna (y las geodas se agrietan antes); 4 magma que se extiende por tus túneles y calienta. El taller se nota: broca (menos golpes y calor), motor (más calor máximo, enfría más), blindaje y Ferra (corazones y escudos), Bram (pico: un bloque de un golpe sin calor), Nita (dinamita 3x3), Ada (ves más filas). Gea también es por turnos: cada toque mueve un carril o te deja abriendo la jaula; los ataques muestran cuántos turnos faltan. Volver por tu cuenta conserva todo el botín (no cuenta como superado). La tabla de abajo es del diseño anterior.
- **Si fallas:** te quedas todas las geodas. Con ellas se mejora **la perforadora de Ada** en el taller (broca: perfora +15%/nivel; blindaje: escudos y un corazón; motor: +8% de velocidad), así que reintentar siempre avanza. Perforar es más rápido que al principio (base 3 + potencia/10 por segundo).
- **Cómo se entra (2026-11-27):** tocando la **Grieta** de tu mina (donde tu pozo choca con los túneles de la primera expedición). Se abre un mapa en corte del planeta con los 5 niveles a su profundidad; al jugar, la perforadora de Ada baja por la Grieta (transición de ~1,5 s) y la primera vez alguien de la cuadrilla da el encargo (Bram, Ada, Ferra, Nita; en Gea, el diario de Elva). Maquetas: `docs/arte/expediciones/`.
- **Orden (2026-11-30):** cada nivel pide su capa de la mina **y haber superado el anterior** (`Combat.previous_done`; el prestige no lo borra). Gea, además, 10 Hundidos liberados.
- **Veta nueva (2026-11-30):** tras cada prestige (mina nueva), la primera victoria en cada expedición da geodas extra (3/4/5/6/8 por nivel). Opcional: nada se bloquea.
- **Tope de generadores (2026-11-30):** 200 por generador en la primera mina; +50 por cada vuelta a la superficie y +10 por cada Hundido liberado, hasta 500 (el último hito). Empuja al prestige y hace que el prestige y los rescates se noten.
- **Primera victoria sobre Gea:** cinemática final (`GeaCinematic`), Elva queda libre (+10% de producción), los Hundidos dejan de atacar en los niveles 2 y 4, llega el segundo reflejo de Selene y se abre el Paso hacia Marte.
- Las ideas originales de géneros distintos (combate por turnos con la cuadrilla, defensa con torretas, salas roguelite) quedan como opciones para otros planetas.

Maquetas: `docs/arte/combate/` (`tests/art/combat_preview.tscn`).

## Rankings (apuntado 2026-11-30, para después de cerrar la Tierra y antes de Marte)

- **Sin nombres de usuario propios ni ranking de avance:** con un final claro el ranking se llena de empates, la partida es local (fácil de falsear) y los nombres libres obligan a moderar (política de Google Play).
- **Sí:** tablas de **Google Play Games** (perfil de Google, sin moderación propia) con cosas que siguen teniendo sentido tras el final: profundidad récord por expedición, tiempo hasta liberar a Elva (carrera), reliquias en una sola mina.
- **Más adelante:** tabla semanal o de temporada ligada al pase de temporada o a las misiones (se reinicia: siempre hay motivo para volver).

## Preguntas abiertas

1. ~~Vidas~~: decidido (ver Combate).
2. **Minas:** ¿cada planeta tiene su propia mina idle, o hay una sola mina que se va ampliando?
3. **Fortalecimiento:** ¿qué estadísticas de combate salen de la mina? Por ejemplo: potencia ← generadores, armadura ← mejoras, vidas ← reliquias.
4. **Los temas de prueba** (espacio, café, cultivo, robots): ¿se retiran, o se reaprovechan como planetas?

## Arte

**Decidido:**
- **Planetas en vectorial**, cada uno con el estilo de su guardián.
- **Lunas en pixel art.**
- **La cuadrilla, la interfaz y los botones son iguales en todos los planetas.** El estilo propio se aplica solo a escenarios, enemigos y jefe.

Cada estilo es un filtro (*shader*) aplicado sobre el escenario dibujado en vectorial; están en `tests/art/planet_shaders.gd`.

| Planeta | Guardián | Estilo |
|---|---|---|
| Tierra | Gea | Cerámica griega de figuras negras |
| Marte | Marte | Mosaico romano |
| Júpiter | Júpiter | Mármol y oro |
| Saturno | Saturno | Grabado antiguo en sepia |
| Urano | Urano | Vidriera celeste |
| Neptuno | Neptuno | Acuarela abisal |
| Venus | Venus | Art nouveau |
| Mercurio | Mercurio | Fuego y hielo partidos |
| El Sol | ¿? | Manuscrito con pan de oro |

**Maquetas:**
- `docs/arte/planetas/`: una imagen por planeta y la hoja `planetas.png`. Se generan con `tests/art/planets_preview.tscn`.
- `docs/arte/`: la comparación inicial entre pixel art y vectorial (`tests/art/art_preview.tscn`).
