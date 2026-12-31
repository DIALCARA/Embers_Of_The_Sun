# Publicar en Google Play: lista de pasos

Marca cada paso al terminarlo y avísame cuando haya que tocar el código (pasos con ⚙).

## Dónde estamos (2026-12-31)

**Hecho:**
- Cuenta de Play Console (personal), app creada, productos creados y compras de prueba correctas.
- Inicio de sesión con Google y guardado en la nube probados en la versión de Play.
- Versión **2 (0.1.1)** en la prueba interna, con los anuncios reales. En Play Store el juego sale como «com.dialcara.excavadora (unreviewed)» hasta que Google lo revise.
- AdMob: app, bloques `embers_recompensa` y `embers_intersticial`, y el móvil del usuario como dispositivo de prueba.
- Páginas de privacidad, borrado de datos y `app-ads.txt` publicados.

**En curso:**
- Ficha de Play Store (textos e imágenes en español): el usuario tiene las instrucciones; falta que confirme que la guardó.
- Ver un vídeo real en el móvil. La cuenta del usuario es de pago por las compras de prueba, así que el turno extra sale sin vídeo: se prueba con «+1 intento (ver vídeo)» en la Grieta. AdMob está en «Debe revisarse / Publicación limitada» hasta vincular la tienda, y puede que no salga ninguno.

**Falta, en este orden:**
1. Guardar la ficha y rellenar «Contenido de la aplicación» (apartado 5).
2. ⚙ Propuesto, a la espera del sí del usuario: avisar cuando no hay vídeo disponible (ahora no dice nada) y no perder el cofre perdido (`scenes/find_popup.gd` lo cierra aunque `Shop.show_rewarded` devuelva false). Textos nuevos en los 13 idiomas; iría en la versión 3.
3. AdMob: completar los datos de pago si sigue la barra roja, y el mensaje de RGPD.
4. Comprobar que `soporte@apks.dialcara.tech` recibe correo.
5. Prueba cerrada: reunir unas 15 personas (mínimo 12 durante 14 días seguidos). Se puede activar AdMob → Configuración → «Apps de prueba» mientras dure; **hay que quitarlo antes del lanzamiento**.
6. Producción; después, vincular la tienda en AdMob.
7. Del usuario: copia de `D:\Dialcara_keys` fuera del PC (no está en git) y consulta con un contador antes de lanzar.

## Ya hecho (código)

- Compras reales con **Google Play Billing 8** (`plugins/android/.../Billing.java` + `core/play_store.gd`):
  - Cada compra se entrega una sola vez.
  - Se recupera lo permanente al reinstalar.
  - Las suscripciones se renuevan mientras Play las confirme.
  - Los precios salen de Play, en la moneda de cada jugador.
- Anuncios con **AdMob** (vídeos con recompensa y publicidad entre niveles), con el formulario de consentimiento de Google (UMP) que exige la UE. La versión de Play usa los IDs reales (2026-12-31); en desarrollo, los de prueba de Google.
- Opciones → «Privacidad de los anuncios» (solo donde la ley lo pide) y «Política de privacidad».
- **Llave de subida** creada en `D:\Dialcara_keys\` (fuera de git; nueva desde el 2026-12-28). **Haz una copia de esa carpeta fuera del PC.**
- **AAB firmado:** `powershell -File tools\export_release.ps1` → `build\embers-release.aab`.
- Páginas de privacidad y borrado de datos en `firebase/public/`; `firebase.json` listo para publicarlas.

## 1. Cuenta de Google Play Console

1. Entra en https://play.google.com/console y crea la cuenta de desarrollador (25 USD, pago único).
   - **Personal:** al ser nueva, Google exige una **prueba cerrada con al menos 12 testers durante 14 días seguidos** antes de poder publicar en producción.
   - **Organización:** se libra de esa prueba, pero pide un número D-U-N-S.
2. Verifica tu identidad (DNI) y el teléfono. Puede tardar unos días.
3. Crea la aplicación:
   - Nombre: «Embers of the Sun: Idle Miner».
   - Juego, gratuito.
   - Idioma predeterminado: español (es-419 o es-ES).

## 2. Productos (Play Console → Monetizar)

Los IDs tienen que ser **exactamente** estos:

| ID | Tipo en Play | Precio base (USD) | Perú (PEN) |
|---|---|---|---|
| `gems_small` | Producto integrado | 0.99 | 2.90 |
| `gems_medium` | Producto integrado | 4.99 | 14.90 |
| `gems_large` | Producto integrado | 9.99 | 29.90 |
| `no_ads` | Producto integrado | 2.99 | 9.90 |
| `starter_pack` | Producto integrado | 1.99 | 4.90 |
| `season_pass` | Producto integrado | 3.99 | 11.90 |
| `no_ads_vip` | Suscripción mensual (plan base con renovación automática) | 2.49 | 7.90 |
| `vip_monthly` | Suscripción mensual (plan base con renovación automática) | 4.99 | 14.90 |

- Para cargar productos, Play pide antes **subir un AAB** a cualquier pista (vale la de prueba interna).
- En «Configuración → Pruebas de licencias», añade tu cuenta de Google. Así podrás comprar en pruebas sin que te cobren.

## 3. AdMob ⚙

1. Crea la cuenta en https://admob.google.com y vincúlala a la app de Play.
2. Crea 2 bloques de anuncios: **Bonificado** (vídeos con recompensa) e **Intersticial** (publicidad entre niveles).
3. En «Privacidad y mensajes», crea el mensaje de **RGPD** (consentimiento europeo).
4. IDs de la app y de los 2 bloques: **puestos** el 2026-12-31 (`core/play_store.gd` y `AndroidManifest.xml` del plugin).
5. `app-ads.txt`: **publicado** en https://dialcara-labs-tech.web.app/app-ads.txt. En Play Console, el sitio web de contacto tiene que ser `https://dialcara-labs-tech.web.app`.
6. Añade tu móvil en AdMob → Configuración → Dispositivos de prueba **antes** de instalar una versión con anuncios reales.
7. Al publicar el juego, vincula la app de AdMob con la ficha de Play.

## 4. Firebase ⚙

1. Consola de Firebase → Configuración del proyecto → app Android `com.dialcara.excavadora` → «Añadir huella digital». Añade las dos:
   - **SHA-1 de la llave de subida:** `F9:A6:20:F2:D6:B3:14:AE:0F:74:71:53:73:98:1D:CF:85:45:0F:B3`.
   - **SHA-1 de la llave de firma de Play:** aparece en Play Console → Integridad de la app → Firma de apps, después de subir el primer AAB.
   - Sin la segunda, el inicio de sesión con Google no funcionará en la versión descargada de Play.
2. Correo de contacto: `soporte@apks.dialcara.tech` (ya puesto en las páginas de privacidad, 2026-12-28).
3. Páginas **publicadas** el 2026-12-31 (para actualizarlas: `npx firebase-tools deploy --only hosting`):
   - https://dialcara-labs-tech.web.app/privacidad.html
   - https://dialcara-labs-tech.web.app/borrar-datos.html

## 5. Ficha y formularios de Play Console

- **Ficha de la tienda:** textos, icono y capturas en [store/ficha.md](store/ficha.md). El gráfico de funciones está en [store/grafico_1024x500.png](store/grafico_1024x500.png).
- **Política de privacidad:** la URL de privacidad del paso 4.
- **Anuncios:** «Sí, contiene anuncios».
- **Acceso a la app:** sin restricciones (no hace falta iniciar sesión).
- **Público objetivo:** 13 años o más.
  - Si marcas menores de 13, entra en la política de Familias y AdMob tendría que limitar los anuncios.
- **Clasificación de contenido (IARC):**
  - Violencia: fantástica leve (criaturas de raíces y piedra, sin sangre).
  - Compras digitales: sí.
  - Apuestas: no.
  - Los cofres perdidos son premios gratis al azar, no se compran.
- **Seguridad de los datos:**

  | Dato | ¿Se recoge? | Para qué | ¿Obligatorio? |
  |---|---|---|---|
  | ID de dispositivo o de publicidad | Sí (AdMob, Firebase) | Publicidad, analíticas de anuncios, funcionalidad (notificaciones) | Obligatorio |
  | Correo electrónico | Sí | Cuenta (vincular con Google) y novedades | **Opcional** |
  | Nombre de usuario o ID de usuario | Sí (ID anónimo de Firebase) | Funcionalidad (guardado en la nube) | Obligatorio |
  | Actividad en la app (progreso de la partida) | Sí | Funcionalidad | Obligatorio |
  | Historial de compras | Sí (Google Play) | Funcionalidad | Obligatorio |
  | Diagnósticos (fallos de anuncios) | Sí (AdMob) | Publicidad | Obligatorio |

  Además, en ese formulario:
  - Datos cifrados en tránsito: **sí**.
  - El usuario puede pedir que se borren: **sí** (URL de borrar-datos).
  - No se venden datos.
- **Declaración del ID de publicidad:** «Sí, la app usa el ID de publicidad» (para publicidad).

## 6. Pruebas y lanzamiento

1. **Prueba interna:** sube `build\embers-release.aab` y añade tu cuenta. Comprueba en el móvil, descargando el juego desde Play:
   - Las compras de prueba.
   - Los vídeos.
   - El inicio de sesión con Google.
   - Las notificaciones.
2. **Prueba cerrada (cuenta personal):** al menos 12 testers durante 14 días.
   - Valen amigos y familia con Android, con una lista de correos en Play Console.
   - Tienen que aceptar la invitación, instalar el juego y no desinstalarlo.
3. **Producción:** después de los 14 días, Play pide un pequeño cuestionario sobre la prueba y revisa la app (de 1 a 7 días).

Antes de cada subida, sube `version/code` y `version/name` en `export_presets.cfg` (preset «Android Play»). Lo hago yo si me lo pides.
