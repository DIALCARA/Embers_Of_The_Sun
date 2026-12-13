# Embers of the Sun: Idle Miner

(Motor interno: Idle Core.)

Motor de juego idle para Android (Godot 4.7, GDScript) con **temas intercambiables**.
Tema principal: **excavadora** (el juego "Embers of the Sun"). Temas de prueba: Espacio, Café, Cultivo, Robots.

## Estructura

```
core/                  Motor genérico (no conoce ningún tema)
  game_state.gd        Autoload "Game": moneda, clic, compra de generadores
  generator.gd         Fórmulas de coste exponencial y producción
  styles.gd            Utilidades de estilo (cajas redondeadas)
  save_system.gd       Autoload "Saves": guardado atómico, copia .bak, tiempo fuera
  settings.gd          Autoload "Settings": sonido y vibración (user://settings.cfg)
  feedback.gd          Autoload "Feedback": sonido + vibración de cada acción
  upgrade.gd           Mejoras: tipos de efecto y condiciones de desbloqueo
  safe_tap.gd          Botones en listas: no compran si el dedo se movió (deslizar)
  achievement.gd       Logros (se generan solos a partir del tema)
  shop.gd              Autoload "Shop": gemas, compras, VIP, boost, anuncios, pase, aspectos
  theme_manager.gd     Autoload "Themes": carga themes/*.json, tema activo
  number_format.gd     NumberFormat.format(1234) -> "1.23K"
scenes/
  main.tscn / main.gd  Pantalla principal (solo presenta datos)
  generator_row.*      Fila de la tienda de generadores
  modal.gd             Base de las ventanas emergentes
  offline_popup.gd     Ventana "¡Bienvenido de vuelta!"
  settings_popup.gd    Ventana de Opciones
  confirm_popup.gd     Ventana "¿Seguro?" (p. ej. antes de Reiniciar)
  upgrade_row.gd       Fila de la pestaña Mejoras
  prestige_popup.gd    Ventana de prestige (reliquias)
  achievement_row.gd   Fila de la pestaña Logros
  toast.gd             Avisos que bajan desde arriba
  store_popup.gd       Tienda
  season_popup.gd      Pase de temporada
  mock_ad_overlay.gd   Pantalla de "anuncio simulado" (solo desarrollo)
assets/sfx/            Efectos de sonido (generados con tools/gen_sounds.py)
tools/                 Scripts auxiliares (no van en el juego)
themes/*.json          Un archivo por tema: nombres, colores y números de la economía
tests/                 Pruebas automáticas
docs/                  Diseño y monetización
```

**Regla de oro:** la lógica vive en `core/`; la interfaz solo lee y escucha señales;
todo lo que cambia entre juegos va en `themes/*.json`.

## Ejecutar

- Abrir la carpeta en Godot 4.7 → F5.
- En modo desarrollo, arriba a la derecha hay un selector de tema.

## Pruebas

```
godot --headless --path . -s tests/run_tests.gd                                         # unitarias
godot --headless --path . res://tests/save_test.tscn  -- --save-dir=user://test_saves   # guardado/offline
godot --headless --path . res://tests/smoke_test.tscn -- --save-dir=user://test_saves   # juego real
godot --headless --path . res://tests/upgrade_test.tscn -- --save-dir=user://test_saves # mejoras
godot --headless --path . res://tests/prestige_test.tscn -- --save-dir=user://test_saves # prestige
godot --headless --path . res://tests/achievement_test.tscn -- --save-dir=user://test_saves # logros
godot --headless --path . res://tests/shop_test.tscn -- --save-dir=user://test_saves     # tienda
godot --path . res://tests/screenshot.tscn -- salida.png [tema] [offline] --save-dir=user://test_saves
```

Las pruebas que usan el juego real **exigen** `--save-dir`, para no tocar nunca la partida de verdad.
Las partidas se guardan en `user://saves/<tema>.json` (en Windows: `%APPDATA%\Godotpp_userdata\Idle Core\saves`).

```
```

## Exportar e instalar en el móvil

```
godot --headless --path . --export-debug Android build/idlecore-debug.apk
adb install -r build/idlecore-debug.apk
adb shell monkey -p dev.idlecore.excavadora -c android.intent.category.LAUNCHER 1
```
Requiere las plantillas de exportación de Android de Godot 4.7.2 (ya instaladas) y JDK 17 + Android SDK.

## Ritmo de la economía

`tests/pacing_sim.tscn` juega solo con la economía real y dice cuándo llega cada generador, cada capa y cada prestige, y cuánto tiempo pasa sin nada nuevo:

```
godot --headless --path . res://tests/pacing_sim.tscn -- --save-dir=user://test_saves 12 activo
godot --headless --path . res://tests/pacing_sim.tscn -- --save-dir=user://test_saves 168 casual exp=0.25 th=1e6
```

- **Perfiles:** `activo` juega sin parar tocando 2 veces por segundo. `casual` entra 10 minutos cada 2 horas.
- **Variantes:** se pueden probar sin tocar el tema con `exp=`, `th=`, `bonus=`, `ms=25,50,100` y `growth=`.
- **Balance actual (noviembre de 2026):**
  - Reliquias = (oro total / 1M)^0,25.
  - Hitos x2 por generador con 25, 50, 100, 150, 200, 300, 400 y 500 unidades.
  - Un jugador casual tiene los 12 generadores en unos 2–3 días, y sus reliquias crecen alrededor de ×2 por día.
  - Con la fórmula anterior, la raíz cuadrada con umbral de 100K, se llegaba a miles de millones de reliquias en 3 días.

## Idiomas

13 idiomas: español (fuente), inglés, portugués, francés, italiano, alemán, ruso, turco, indonesio, japonés, coreano, chino simplificado y chino tradicional.

- Las tablas están en `locale/<código>.json` y la lógica en `core/i18n.gd`. Por defecto se usa el idioma del móvil; si no está traducido, el inglés.
- El jugador lo cambia en Opciones → Idioma.
- `python tools/i18n.py` extrae los textos y sincroniza las tablas. `python tools/i18n.py --missing en` lista lo que falta.
- `python tools/i18n_candidates.py` busca textos visibles que aún no pasan por `tr()`.
El identificador `dev.idlecore.excavadora` es **provisional**: el definitivo se elige antes de publicar.

## Ajustar la economía

En `themes/<tema>.json`:
- `economy.cost_growth`: cuánto sube el precio por unidad (1.15 = +15%). Se puede sobrescribir por generador con `cost_growth`.
- `economy.offline_max_hours`: horas máximas que cuentan fuera (4). La VIP sumará horas extra.
- `economy.offline_efficiency`: fracción de la producción ganada fuera (0.5). El anuncio x2 la completa.
- `generators[].base_cost` / `base_production`: precio inicial y producción por unidad por segundo.

## Hoja de ruta (MVP)

1. [x] Moneda principal y botón de clic (con rebote y "+X" flotante)
2. [x] Generadores con coste exponencial (compra x1 / x10 / x100 / MAX)
3. [x] Producción automática por segundo (contador fluido, por fotograma)
4. [x] Guardado automático y ganancias offline (4 h máx. al 50%, a prueba de cortes y de trampas con el reloj)
5. [x] Formato de números grandes
6. [x] Exportar APK de prueba (probado en Redmi Note 14 Pro 5G, Android 16)

### Fase 1: pulido de pantalla [x]
- Distribución para pantallas altas: botón centrado y tienda en panel inferior
- Márgenes de zona segura (notch)
- Toque multidedo, partículas, texto con contorno, sonido con tono variable y vibración
- Destello al comprar y animación al revelar un generador nuevo
- Opciones: sonido y vibración (se guardan aparte de la partida)

### Fase 2: mejoras [x]
- Pestañas Generadores / Mejoras; la pestaña avisa cuántas hay y se resalta si puedes pagar alguna
- Por generador: 4 escalones (10, 25, 50, 100 unidades) que multiplican x2, x2, x2, x3
- De toque: +1, x2, % de la producción por segundo; y mejora global x1.5
- Se definen en `themes/<tema>.json` (`economy.upgrade_tiers`, `generators[].upgrade_names`, `upgrades`)
- Arreglado: la tienda no se deslizaba si el gesto empezaba sobre una fila

### Fase 3: prestige [x]
- Reliquias totales = floor(sqrt(oro ganado en TODAS las partidas / 100K)); +10% de producción cada una
- Se reinicia: moneda, generadores y mejoras. Se conserva: reliquias y lo ganado en total
- Botón bajo la producción (aparece al 10% de la primera reliquia, se ilumina si hay disponibles)
- Ventana con lo que ganarías, el bonus antes/después y un consejo de cuándo conviene
- Configurable por tema en `prestige` (nombre, acción, descripción, umbral, bonus)

### Fase 4: contenido, logros y monetización [x]
- Excavadora: 12 generadores (hasta la Forja del núcleo) y 9 mejoras propias; temas de prueba: 10
- Logros: 51 en Excavadora, +2% de producción cada uno, sobreviven al prestige; avisos agrupados
- Tienda (backend SIMULADO en desarrollo): gemas, Sin anuncios, VIP mensual, pack de inicio,
  pase de temporada mensual (10 niveles gratis/premium), aspectos del pico, salto en el tiempo,
  boost x2 por anuncio o gemas, x2 de lo offline por anuncio
- Las compras son de la cuenta (`store.json`), no de la partida: sobreviven al prestige y a Reiniciar
- Pendiente para publicar: sustituir el backend simulado por Google Play Billing + AdMob

### Fase 5: la mina (apartado visual) [x]
- El botón se sustituye por una **mina en corte** que ocupa el fondo: tocar la mina = picar
  (onda, temblor, esquirlas del color de la roca, y la cuadrilla acelera un momento)
- 4 túneles (uno por capa) con 3 generadores cada uno, cada uno con su animación;
  los túneles se abren al desbloquear generadores de esa capa, y lo que viene se ve en silueta
- Al abrir la 4.ª capa aparece el guardián dormido del planeta (Tierra: Gea)
- Escenario con el estilo del planeta (filtro/shader); cuadrilla e interfaz sin filtro, iguales en todos
- Código en `scenes/mine/`: `MineView` (la junta todo), `MineBackdrop` (escenario fijo),
  `MineActors` (lo que se mueve), `MineLayout` (posiciones), `Planets` + `PlanetShaders` (estilos)
- El tema elige su planeta con `"planet": "<id>"` en su JSON (excavadora = `tierra`)

### Fase 6: expediciones, nivel 1 "Descenso" [x]
- Botón **Expediciones** en la pantalla principal → ventana con estadísticas, intentos y los 5 niveles
- Estadísticas desde la mina (`core/combat.gd`, autoload `Combat`):
  - Potencia: 10 + unidades × posición del generador
  - Armadura: 5 por mejora, y cada 25 da un escudo
  - Corazones: 3, +1 con 1 reliquia, +1 con 3
- Intentos: 5, se recarga 1 cada 20 min (10 con VIP). Vídeo: +1 intento sin límite. Reserva gratis cada 12 h según el nivel de cuenta (ver docs/monetizacion.md) Se guardan con la partida
- Desbloqueo por profundidad de la mina (nivel 1: capa de roca). Los niveles 2-5 se ven como "Próximamente"
- Nivel 1 (`scenes/combat/`): la lógica está en `DescentRun` (se prueba sin pantalla); el dibujo en `DescentLevel`
  - La excavadora baja sola; mantienes pulsado un lado para desviarte. El basalto no se rompe
  - Peligros: derrumbes avisados con una columna roja y raíces vivas
  - Botín: oro (que escala con la producción), cristales, geodas y combos
  - Al llegar a 160 m: todo el botín y un bonus. Si te derrotan: la mitad del oro y todas las geodas
- Pruebas: `tests/combat_test.tscn` y `tests/earth_test.tscn` (niveles 2-5, Gea, Selene)

Diseño completo (sistema solar, niveles de acción, lore y arte): [docs/diseno.md](docs/diseno.md).
Monetización: [docs/monetizacion.md](docs/monetizacion.md).
