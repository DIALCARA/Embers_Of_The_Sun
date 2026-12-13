# Plan de monetización

Se implementa **después** del MVP, cuando el juego ya sea divertido. Aun así, el motor
se diseña desde ahora para soportarlo (multiplicadores, flags de "sin anuncios", cosméticos como datos).

## Modelos acordados y cómo se implementan

| Modelo | Tecnología | Tipo de producto en Google Play | Ejemplo en el juego |
|---|---|---|---|
| Anuncios con recompensa | AdMob (rewarded) | — | x2 producción 1 h, duplicar ganancias offline, cofre gratis |
| Compras dentro de la app | Play Billing | Consumible | Paquetes de gemas (moneda premium) |
| Eliminar anuncios | Play Billing | No consumible | Las recompensas se reciben sin ver el anuncio |
| Suscripción VIP | Play Billing | Suscripción | x2 permanente, sin anuncios, +offline, gemas diarias |
| Pack de inicio | Play Billing | No consumible (oferta única) | Gemas + generador + cosmético, con descuento, por tiempo limitado |
| Pase de temporada | Play Billing | No consumible por temporada | Ruta de recompensas gratis/premium que se renueva cada ~30 días |
| Cosméticos | Play Billing / gemas | No consumible | Pieles del taladro, colores, efectos de partículas |

## Niveles de cuenta (decidido 2026-11-24)

**Cada nivel tiene lo suyo y todo lo del anterior.** Hay dos tipos de anuncio:
- **Publicidad entre niveles** (interstitial): la impone el juego.
- **Vídeos con recompensa:** los elige el jugador y **siempre son ilimitados**, en todos los niveles.

| | Gratis | Sin anuncios | Sin anuncios VIP | VIP |
|---|---|---|---|---|
| Precio | — | 2,99 € (pago único) | 2,49 €/mes | 4,99 €/mes |
| Publicidad entre niveles | Sí | No | No | No |
| Recompensa sin vídeo | x1 | x2 | x2 | **x4** |
| Recompensa viendo un vídeo | x2 | — | x3 (50 % del salto a x4, por definir) | — |
| Reserva de intentos gratis (cada 12 h) | — | 5 | 10 | 15 |
| Boost de producción 4 h | Vídeo: x2 | x2 gratis 1 cada 12 h; luego vídeo: x2 | x2 gratis 1 cada 12 h; luego vídeo: x3 | x4 gratis, sin límite |
| Cofres perdidos (mini bonus) | Vídeo | Tocar (3 por hora); luego vídeo | Tocar, sin límite | Tocar, sin límite, premio x2 |
| Vídeo = +1 intento, sin límite | Sí | Sí | Sí | Sí |
| Producción x2, +4 h fuera, intentos el doble de rápido, 20 gemas/día, aspecto Real | — | — | — | Sí |

**Dónde se aplica la recompensa x1/x2/x3/x4:**
- Ganancias offline.
- Oro al terminar una expedición.
- Boost de producción de 4 h (máximo 12 h acumuladas).

**Cofres perdidos (hallazgos):**
- Aparecen en la mina cada 3-6 minutos de juego y se esconden a los 20 s.
- Solo aparecen mientras estás en la mina, sin ventanas abiertas.
- Premio al azar:
  - 50 %: oro, equivalente a 2-5 minutos de tu producción.
  - 25 %: 2-5 gemas.
  - 25 %: frenesí, producción x5 durante 30 s.
- El VIP recibe el doble.

**Boost:** el tope de 12 h acumuladas sigue para todos.

**Publicidad entre niveles:** solo en cuentas gratis.
- Sale tras una expedición o un prestige.
- Como mucho una cada 3 minutos, y nunca en la primera sesión.

**Reserva de intentos:** se llena cada 12 h, y lo que no se usa no se acumula.
- Un botón rellena los intentos hasta el máximo (5) sacando de la reserva.

**Código:**
- `Shop.tier()`, `reward_free_mult()`, `reward_video_mult()` y `maybe_show_interstitial()` están en `core/shop.gd`.
- La reserva está en `core/combat.gd`.

## Misiones y bono de conexión

El código está en `core/missions.gd`, la ventana en `scenes/missions_popup.gd` y el inventario del taller en `core/workshop.gd`. Todo es de la cuenta, no de una partida, y los periodos se cuentan en hora local.

| Periodo | Misiones | Premio por misión | Cofre al cobrarlas todas |
|---|---|---|---|
| Diarias | 3 (4 con Sin anuncios VIP y VIP) | 10 min de oro + 5 gemas + 15 XP del pase | 10 gemas |
| Semanales (lunes a domingo) | 5 | 30 min de oro + 15 gemas + 40 XP | 60 gemas + **Caja de piezas** (taller) |
| Mensuales | 5 | 3 h de oro + 40 gemas + 100 XP | 200 gemas + **Plano dorado** (taller); +100 gemas con el pase premium |

Tipos de misión: tocar la mina, comprar generadores o mejoras, ganar oro, abrir cofres perdidos, jugar expediciones, llegar hondo en una expedición, desbloquear logros, hacer prestige y jugar en días distintos. Solo se piden las que ya se pueden hacer; por ejemplo, las expediciones no aparecen hasta abrir la capa de roca.

**Bono de conexión:** 7 días que van subiendo.

| Día | Premio |
|---|---|
| 1 | 15 min de oro |
| 2 | 10 gemas |
| 3 | 45 min de oro |
| 4 | 20 gemas |
| 5 | Producción x2 durante 2 h |
| 6 | 35 gemas |
| 7 | 50 gemas + **Engranaje de Brasa** (taller) |

- Si el jugador falta un día, no pierde la racha: al volver cobra el día siguiente.
- Cada semana completa multiplica los premios: x1,5, x2… hasta x3.
- Al abrir el juego, si hay premio de conexión por cobrar, la ventana se abre sola.

**Según el nivel de cuenta:**

| | Oro de las misiones | Gemas | Cambiar misión |
|---|---|---|---|
| Gratis | x1, o x2 viendo un vídeo | normales | con vídeo |
| Sin anuncios | x2 | normales | con vídeo |
| Sin anuncios VIP | x2, o x3 viendo un vídeo; 4.ª misión diaria | normales | 1 gratis al día, luego con vídeo |
| VIP | x4; 4.ª misión diaria | x2, también en el bono de conexión | 3 gratis al día, luego con vídeo |

Las misiones mensuales no se pueden cambiar.

## Arquitectura prevista

- Autoload `Shop` con una interfaz común y dos implementaciones:
  - **Mock** (desarrollo/PC): compras y anuncios simulados, para probar todo sin Google Play.
  - **Android**: plugins oficiales de Godot para AdMob y Google Play Billing.
- Los productos se definen en datos (`products.json`); el código solo conoce el tipo de producto.
- Los cosméticos encajan con el sistema de temas: son variaciones de colores y assets.

## Requisitos antes de publicar

- Cuenta de Google Play Console (pago único de 25 USD) y, si aplica, perfil de pagos.
- **Política de privacidad** publicada (obligatoria con anuncios).
- **Consentimiento de anuncios (UMP)** para usuarios de la UE/EEE y del Reino Unido.
- Formulario de **seguridad de datos** y clasificación de contenido en la Play Console.
- No dirigir el juego a niños menores de 13 años, o se aplican las reglas de *Familias*, que son mucho más estrictas con los anuncios.
- Verificar los recibos de compra (idealmente en un servidor) para evitar fraudes en suscripciones y pases.

## Principios de diseño (para no castigar a los jugadores)

- Todo el contenido de juego se puede conseguir gratis; pagar acelera o es estético.
- Anuncios **solo con recompensa y siempre opcionales**: sin intersticiales forzados.
- La VIP y el pase deben dar valor claro, sin que quien no paga sienta que se queda bloqueado.
