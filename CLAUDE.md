# IdleCore / Embers of the Sun

Nombre del juego (decidido el 2026-11-26): **Embers of the Sun: Idle Miner**. Se usa en inglés en los 13 idiomas. Por dentro el tema y el paquete siguen llamándose `excavadora`.

Juego idle para Android (Google Play) hecho en Godot 4.7.2 (GDScript, renderer GL Compatibility, vertical 720x1280). El usuario escribe en español; Claude se encarga de la implementación paso a paso.

- Estructura, pruebas y comandos de exportación: [README.md](README.md)
- Diseño del juego y planetas: [docs/diseno.md](docs/diseno.md)
- Historia completa (fuente de verdad del lore): [docs/lore.md](docs/lore.md)
- Plan de monetización: [docs/monetizacion.md](docs/monetizacion.md)

## Reglas importantes

- **Arquitectura:** el motor genérico está en `core/` y cada tema es un `themes/*.json`. El tema principal es `excavadora`; espacio, café, cultivo y robots son temas de prueba: ya no hay selector en el juego (se quitó porque rompía el lore); solo se usan desde las pruebas.
- **El orden de los autoloads importa:** I18n, Themes, Combat, Game, Settings, Feedback, Shop, Saves, Workshop, Missions, Cloud, Notify. Saves lee `--save-dir` en su `_init()`.
- **Idiomas (13):** el texto fuente está en español dentro del código.
  - Todo texto visible pasa por `tr("...")` (o `I18n.t("...")` en funciones estáticas). Los datos en constantes y los textos del tema se traducen al mostrarse o al cargar el tema.
  - Las frases con varios datos se escriben enteras, sin pegar trozos ni plurales con `+ "s"`.
  - Tras añadir o cambiar textos: `python tools/i18n.py` sincroniza `locale/*.json` y dice cuántos faltan en cada idioma. Hay que traducirlos todos.
  - Las pruebas corren en español (`--save-dir` fuerza `es`); para capturas en otro idioma se añade `--lang=en`.
- **Pruebas:**
  - Las que tocan autoloads se ejecutan siempre con `-- --save-dir=user://test_saves`, para no pisar la partida real del usuario.
  - Hay que lanzar Godot con `Start-Process` + `WaitForExit(timeout)`, porque un error de sintaxis en GDScript deja la escena colgada.
  - El ejecutable de consola está en `%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64_console.exe`.
- **Tienda:** el backend es SIMULADO (solo en depuración). El estado de la cuenta se guarda en `<save_dir>/store.json`.
- **Móvil de pruebas:** Redmi Note 14 Pro 5G, número de serie adb `8DPRNNGI85QOPJSW`.
  - Instalar con `adb install -r build\idlecore-debug.apk`.
  - Capturas: `adb shell screencap -p /sdcard/cap.png` y después `adb pull`.
  - El juego se instala como "Embers of the Sun".
  - Para probar con progreso, usar el tema robots. **Nunca sobrescribir la partida de excavadora del usuario.**
- **Carpeta user:// en el PC:** está fijada (`custom_user_dir_name`) a `Godot/app_userdata/Idle Core`, para que las partidas no se muevan si cambia el nombre.
- **Icono:** las fuentes están en `art/icon/` (con `.gdignore`). `python art/icon/make_icon.py` escribe los SVG, y `art/icon/render.gd` los pasa a PNG en `assets/icon/` (los usa la exportación de Android). `art/icon/play_store_512.png` es el icono para la ficha de Play.
- **Editor abierto:** el usuario suele tener Godot abierto mientras se edita. Si cambia `project.godot`, hay que pedirle que recargue el proyecto.
- **Git:** solo se hace commit cuando el usuario lo pida.

## Estado

- **Lore aprobado (2026-11-27):** [docs/lore.md](docs/lore.md). El jefe de Saturno se llama Saturno (antes Cronos).
- **Hecho:** MVP, mejoras, prestige, logros (51), 12 generadores y tienda simulada con los 7 modelos de monetización.
- **Siguiente:** rediseño visual. La mina se mostrará en corte, con estratos, túneles y generadores visibles. Las maquetas de los estilos pixel y vectorial están en `docs/arte/` (se generan con `tests/art/art_preview.tscn`). Falta que el usuario elija estilo.
- **Taller (2026-11-26):** se entra tocando la caseta de la superficie (`MineLayout.house_rect`, `main._on_house_tapped`, `scenes/workshop_popup.gd`). Ferra lo abre con el primer objeto o la primera reliquia, y un "!" en la caseta avisa de novedades. Muestra el material, la cuadrilla, los Hundidos y el diario de Elva Soler (1 página + 1 por reliquia, `Workshop.PAGES`).
  - **Cuadrilla (2026-11-27):** `Workshop.CREW`, niveles 0..5 con geodas (`Combat.geodes`) y objetos (`LEVEL_COST`). Bram, Nita y Ada multiplican generadores (`Game._recalculate` → `Workshop.generator_multiplier`); Ferra da potencia y escudos en las expediciones (`Combat.power/shields`).
  - **Hundidos:** llaves de brasa desde la página 6 del diario (`Workshop.rescue`), +2% global cada uno, 99 como máximo; los 8 primeros con nombre (`Workshop.SUNKEN`).
  - Todo es de la cuenta (`workshop.json`): no se pierde con el prestige. Tras cambiar niveles o liberados se llama a `Game.refresh_bonuses()`.
  - Los liberados (hasta 5) pasean por la superficie con su farol (`MineActors._freed_sunken`).
  - Falta: las otras ideas de las geodas. Las lunas, Selene, Helios y el Consejo de cuadrillas están aprobados en lore.md (2026-11-27).
- **Cinemáticas (2026-11-27):** base `Cinematic` + `StoryArt` en `scenes/story/` (escenas dibujadas por código, una frase cada una, toque para avanzar, Saltar). Se muestran con `main.play_cinematic()` en una capa propia, nunca dos a la vez.
  - `IntroCinematic` (`scenes/intro/`): 7 escenas; sale la primera vez (`Settings.intro_seen`) y desde Opciones → "Ver la historia".
  - `PrestigeCinematic`: al volver a la superficie en la Tierra (sube el cofre, se sellan las galerías, invernaderos, pozo nuevo, "+N Reliquias"). No sale en las pruebas.
  - Las frases van en `const LINES` (las lee `tools/i18n.py`, LIST_FILES). Capturas: `screenshot.tscn -- <png> excavadora intro0..6 | prestige0..3`.
- **Tierra completa (2026-11-27):**
  - **Noche de Selene:** `core/selene.gd` (luna llena real, 3 días): geodas x2 en expediciones, luna en el cielo, reflejos en el taller. En las pruebas `TestUtil.clear_dir` pone `Selene.force = 0`.
  - **Niveles 2-4:** variantes de `DescentRun` (`CONFIG` por nivel: `hazard`, `pool` de salas, densidad de geodas, `hot`). **Nivel 5:** `GeaRun` + `GeaLevel` (rescatar 6 Hundidos bajo sus ataques); pide 10 liberados (`Combat.GEA_RESCUES`). La primera victoria lanza `GeaCinematic` y `Workshop.free_elva()`.
  - **Entrada a las expediciones (sin botón arriba):** la **Grieta** al fondo de la galería más honda (`MineLayout.grieta_rect`, dibujo en `MineActors._grieta`, toque en `main._input`) abre `ExpeditionPopup`, que es un mapa en corte (`ExpeditionMap`). Entrar/salir pasa por `LevelTransition` (bajada/subida) y la primera vez de cada nivel sale el encargo de la cuadrilla (`Briefing`, guardado en `Workshop.briefed`). Transición y encargos no salen en las pruebas.
  - **Objetivos por nivel** (`DescentRun.CONFIG`: `cages`, `geode_goal`) y **la perforadora de Ada** en el taller (`Workshop.DRILL`: broca, blindaje, motor; se paga con geodas y se aplica en `DescentLevel`/`GeaLevel` y `Combat.shields/hearts`). Los rescates del nivel 2 suman `Workshop.key_credit`.
  - Avisos de historia al abrir cada capa (`Workshop.take_layer_news`, solo fuera de las pruebas).
  - Pruebas: `tests/earth_test.tscn`. Capturas: `nivel2..4`, `gea`, `geafin0..4`, `selene [taller]`.
- **Sonido, inventario y lore de la Tierra (2026-11-30):**
  - **Audio:** `Feedback` (autoload) toca 16 efectos (`assets/sfx`, `tools/gen_sounds.py`) y 4 bucles de música con fundido (`assets/music`: mina, expedicion, gea, historia; `tools/gen_music.py`; en el `.import` va `loop_mode=2`). `Feedback.music(pista)`; main elige con `_music_here()`. Opciones: Sonido, **Música** y Vibración (`Settings.music_enabled`).
  - **Inventario:** marcador de geodas y gemas bajo el oro (`InventoryChip`) → `InventoryPopup` (recursos, objetos, progreso) → `MilestonesPopup` (hitos de los generadores; también desde la pestaña Logros).
  - **Niveles en orden:** `Combat.previous_done`.
  - **Lore:** carta de la Junta en la capa de cristal (`Workshop.JUNTA`, `JuntaLetterPopup`), escena del primer rescate (`RescueCinematic`, señal `Workshop.sunken_freed`), y tras Gea la Brasa en el taller con Ferra ("no abras el farol") y una frase de Elva por visita (`Workshop.ELVA_LINES`). Capturas: `inventario`, `hitos`, `carta`, `rescate0..3`, `elva taller`.
  - **Regla: todo lo que toca el lore tiene animación.** `LoreMoment` (scenes/story, una escena con dibujo, frase, título y Continuar): cada Hundido liberado (el primero es `RescueCinematic`), cada página del diario, cada capa nueva, cada reflejo de Selene, la apertura del taller y el sobre de la Junta. `main.queue_lore()` los pone en fila (nunca durante un nivel); `Workshop.take_lore_moments()` + `Workshop.moments` (guardado) dicen cuáles faltan. Solo en la partida real (`main._story_on()`). Capturas: `momento-rescate|pagina|capa2..4|selene|taller|carta`.
- **Tope, guía y vetas (2026-11-30):**
  - **Tope de generadores:** `economy.cap` del tema (excavadora: 200 + 50 por prestige + 10 por Hundido liberado, máx. 500). `Game.generator_cap()`, `Game.room(g)`; `buy`/`buy_max` no pasan del tope. La fila muestra "200/200 · tope de la mina" y el botón "Tope"; Hitos y Prestige explican cómo sube.
  - **Ferra como guía:** tutoriales e indicaciones los cuenta Ferra (`FerraGuide`: retrato animado, bocadillo que se escribe, brillo y flecha sobre lo señalado; tocar lo señalado o el bocadillo la despide). `main.say(texto, objetivo, id)`; `main._check_guide()` decide cuándo (cavar, comprar, mejoras, hito, inventario, Grieta, taller, llaves, prestige, veta, tope, sube el tope). Cada id sale una vez (`Workshop.take_moment("guia_<id>")`); en partidas avanzadas lo básico se marca visto sin mostrarse. Las escenas grandes siguen siendo solo para la historia. Capturas: `guia-comprar|caseta|tope`.
  - **Veta nueva:** el prestige NO reinicia las expediciones; en cada mina nueva la primera victoria de cada nivel da `Combat.VEIN_GEODES` geodas extra (`Combat.veins`, se vacía en `Combat.new_mine()` desde `Game.prestige`). Se ve en el mapa (cristal que late), en la ficha y en los resultados. Captura: `resultado-veta`.
- **Cabecera (2026-11-30):** oro con la producción al lado ("Oro / +X/s"); a la derecha, misiones (globo de pendientes), tienda y opciones como iconos (`HudIcon`, dibujados). Debajo, una fila (`%InfoRow`): inventario (`InventoryChip`: geodas, gemas y piezas del taller) … reliquias (medallón + "N · +X% (+pendientes)") y multiplicador (rayo; "play" rojo si hace falta vídeo). Los avisos (Toast) bajan debajo de esa fila. "Reiniciar" (borrar partida, con confirmación) está en Opciones, encima de Cerrar. Pendiente: rankings, ver docs/diseno.md.
- **Inventario con pestañas (2026-11-30):** Recursos · Archivo (diario de Elva, reliquias con nombre `Workshop.RELICS`, Hundidos liberados, cartas de la Junta para releer, reflejos de Selene) · Colección (minerales `Workshop.MINERALS` + `roll_mineral` al ganar en niveles 1-4, aspectos del pico para equipar, récords). La colección suma a la producción (`Workshop.collection_multiplier`). Reliquias y minerales están marcados como propuesta en lore.md. Capturas: `archivo|coleccion [abajo]`. Engarces de gemas: ver la línea siguiente.
- **Tallas del pico (2026-11-30):** `Workshop.CUTS` (8, una por Hundido con nombre), 3 huecos (1/4/8 liberados), niveles con gemas 20/40/80/150/250 + geodas 2..10; solo engarzadas hacen efecto (toque, minerales, offline, cofres, descuento de geodas, producción, escudos, duración del boost). Cada nivel = un capítulo (`Workshop.CHAPTERS`, señal `chapter_unlocked` → `LoreMoment.chapter`). Ventana `CutsPopup` (desde el taller y el inventario); capítulos en Archivo; lámparas de color en la superficie. Historia en lore.md (propuesta): Elva no miente, calla. Capturas: `tallas [abajo]`, `momento-capitulo`.
- **La Brida (2026-12-01):** `Workshop.BRIDA` (de momento solo "bocado", Tierra; `BRIDA_PIECES` = 8). El primer mineral trae el plano (momento "brida_plano"); con los 8 minerales, el taller forja el bocado (25 geodas, +10% producción, señal `brida_forged` → `LoreMoment.brida(1)`). Se ve en el taller, el Archivo y la Colección. Talla de Irene: si ya tienes los minerales de esa expedición, `Workshop.rumbo_geodes` da +1 geoda por nivel al ganar. Capturas: `momento-plano|bocado`.
- **Selene y el descenso (2026-12-01):** minijuego "El reflejo" (`scenes/moons/selene_game.gd`, `SeleneGame` + `Board` generado y siempre resoluble): charco de plata en la superficie en la Noche de Selene (`MineView.pool_global_rect`, `main._open_selene_game`), 3 reflejos por noche (`Workshop.selene_game_left/solve_selene_puzzle`); el recuerdo nocturno ya no llega solo. Capturas: `reflejo`, `charco`. Descenso más fluido: la excavadora sigue al dedo (`DescentRun.target_col`, guía de columna), el avance de un bloque no se pierde al cambiar de rumbo (`_damage`), movimiento suavizado (`DescentLevel._vis`); Gea igual (carril bajo el dedo). Captura: `descenso dedo`.
- **Final de la Tierra (2026-12-01):** tras Gea, llave fija (`Workshop.KEY_AFTER_GEA`), llave maestra (`rescue_master`, con 25), Hundidos atrapados en todos los descensos (`DescentRun.after_gea`, `Workshop.free_found`); los liberados traen 1 geoda/día (`pending_geodes/collect_geodes`, tope 2 días). Solo los 8 con nombre tienen escena de rescate; escenas de grupo a 25/50/75 (`LoreMoment.crowd`) y el final con los 99 + Elva (`EarthEndCinematic`, "Fin del capítulo 1"). Capturas: `momento-orden`, `final0..3`.
- **Taller visual y avisos (2026-12-01):** `WorkshopScene` (cabecera del taller): Bram, Nita, Ada, Ferra y la perforadora cambian de aspecto con su nivel. Captura: `taller cuadrilla`. Avisos locales: `AlarmStore` (setAndAllowWhileIdle + se guardan y `BootReceiver` los reprograma al reiniciar); en Xiaomi/Huawei/Oppo… Opciones muestra "Permitir avisos en este móvil" (pantalla de inicio automático del fabricante) y "Probar aviso (20 s)". Causa encontrada en el Redmi: inicio automático denegado (MIUIOP 10008) y app en el grupo "rare".
- **Camino a Gea (2026-12-07):** llave antes de Gea = `KEY_BASE + KEY_STEP × liberados` (5, 6, 7…: 95 geodas para 10). Ferra explica el objetivo: tarjeta "Ferra te aconseja" arriba del taller (`Workshop.current_goal()` + `geode_tips()`, solo lo que se puede hacer ahora), guías `gea_meta` y `geodas_donde`, y "Próxima llave: X de Y geodas" en los resultados de cada expedición. Captura: `objetivo`.
- **Barrido y cuadrilla de expedición (2026-12-07):** en la ficha de un nivel superado, "Mandar a Ada" (`Combat.sweep`: gasta un intento, geodas `SWEEP_GEODES` + 1 por cada 3 niveles de la perforadora, oro, mineral, jaula del nivel 2; NO cobra la veta). Debajo del mapa, la cuadrilla de expedición (`Workshop.trips`, `send_trip/collect_trips`): un miembro sale 2/4/8 h y vuelve con `TRIP_GEODES` + su nivel; huecos con 0/4/8 liberados. "!" en la Grieta al volver, aviso local `Notify.ID_CREW` (5), guías `barrido` y `cuadrilla_exp`. `ExpeditionPopup` ahora es desplazable. Capturas: `expediciones cuadrilla-exp [libre] [abajo]`.
- **La bajada por turnos (2026-12-07):** los niveles 1-4 ya no son arcade. `DescentRun` = mapa de rutas (`layers`, `choose`, `linked`; salas `ROOMS`: geodas, veta, derrumbe, fragua, jaula, camara) + salas de 7x9 por turnos (`act` hacia una casilla, `wait`, pico de Bram `arm_pick`, dinamita de Nita `dynamite`) + **calor** (`HEAT`/`max_heat`; pasarse = un corazón; geoda cavada por encima de `hot_at` se agrieta). Taller: broca = menos golpes y menos calor, motor = más calor máximo y enfriado, Ada = filas visibles (`vision`), Bram/Nita = usos. Peligro propio: 1 raíces que persiguen, 2 Hundidos que patrullan + jaulas, 3 cristales que caen (aviso con cuenta atrás), 4 magma que se extiende (se puede cavar, quema). Volver por tu cuenta (`retreat`, estado "left") conserva todo el botín. `GeaRun` también por turnos (`act(lane)`, ataques con cuenta `t`, calor al abrir jaulas). `tests/descent_bot.gd` (DescentBot) juega ambos en pruebas y capturas. Capturas: `mapa`, `nivelN-T`, `gea`.
- **Superficie limpia y casetas (2026-12-07):** arriba solo el oro (56 px) y los iconos; fuera el título, el chip de inventario, el botón de reliquias, el multiplicador y la pestaña Logros (`main._clean_top`, `SKY_ROOM` de cielo libre). En la superficie, 3 casetas (`MineLayout.building_rect(0..2)`): **barracón** (`BarracksPopup`: turno extra = el boost), **taller** (`WorkshopPopup`, con botón a la vitrina = `InventoryPopup`) y **Junta** (`JuntaPopup`: volver a la superficie + logros → `AchievementsPopup`). "!" en la Junta si el prestige da reliquias, en el barracón si hay boost gratis. **Día y noche reales** (`core/day_night.gd`, hora local del móvil; `DayNight.force_hour` en pruebas/capturas `hora<h>`): en la Tierra el cielo, el sol (que se apaga), las estrellas, la luna en su fase, ventanas y farol se dibujan SIN filtro en `MineActors._surface_scene` (el filtro griego los volvía ocres). Capturas: `hora10 sin-avisos`, `barracon`, `junta`, `logros`. Siguiente: el interior del taller (ancho, 3 zonas, paneles que suben), luego barracón (cuadrilla, liberados, cuadrilla de expedición) y Junta (reliquias, cartas).
- **Más adelante:**
  - La capa de acción: sistema solar, 5 niveles por planeta y un jefe mitológico.
  - Los plugins reales de Billing y AdMob, y la publicación en Play.
  - El vídeo promocional con el plugin lemo-opuscar.

## Firebase (nube) y plugin de Android

- Proyecto `dialcara-labs-tech`, compartido por todos los juegos del estudio Dialcara. El paquete Android es `com.dialcara.excavadora`.
- `android/google-services.json` (no va a git) y `firebase/firestore.rules`. Las reglas se publican a mano: consola → Firestore → Reglas. **Cada vez que cambie el archivo hay que volver a publicarlas.**
- `core/cloud.gd` (por REST):
  - Cuenta anónima, que se puede vincular con Google.
  - Copia de la partida en `players/{uid}/saves/excavadora`.
  - Perfil entre juegos en `players/{uid}.games`.
  - Correo de novedades en `contacts/{uid}`.
  - "Borrar mis datos".
  - Solo se activa en el móvil o con `--cloud`.
- `core/notify.gd`: push por temas (`all`, `game_excavadora`, `lang_<idioma>`) y avisos locales al salir del juego.
- **Plugin nativo** `DialcaraServices`:
  - Código Java en `plugins/android/` (con `.gdignore`). Se compila con `gradlew assembleRelease`, que copia el `.aar` a `addons/dialcara_services/bin/`.
  - El addon `addons/dialcara_services` lo mete en el APK junto con sus dependencias. Si se añade una dependencia, va en `build.gradle` **y** en `plugin.gd`.
  - La configuración de Firebase del plugin está en `plugins/android/src/main/res/values/firebase_config.xml`, copiada de `google-services.json`.
- **Exportación:** se exporta con Gradle (`use_gradle_build=true`; la plantilla está en `android/build`). Godot headless se queda colgado después de `[ DONE ] export`: esperar ese texto y matar el proceso.
- **Pruebas:** `tests/cloud_test.tscn` usa el proyecto REAL: crea una cuenta de prueba y la borra al terminar. Necesita internet y `-- --save-dir=user://test_saves --cloud`. Las notificaciones se prueban en `missions_test` con un plugin falso.
- **Pendiente para publicar:**
  - Añadir el SHA-1 de la llave de release en Firebase.
  - Política de privacidad y URL de borrado de datos en Play Console.
