# Mi Bolsa — contexto del proyecto

App (Android e iPhone, **Capacitor 8**, mismo sistema que La Meua Lliga) que enseña a cada persona su situación en las **Listas de Empleo Temporal de la Conselleria de Sanidad** (Comunitat Valenciana), incluido el **SES** (Locutor C.I.C.U., Técnico Emergencias Sanitarias, Enfermera/o y Médico SAMU; departamentos SES Alicante, Castellón y Valencia). App **no oficial**. Nombre: **«Mi Bolsa Salut»** (19/11/2026; debajo del icono «Mi Bolsa», que es lo que cabe en iPhone). `appId` `es.mjtbapps.mibolsa`. No usar «GVA» ni parecerse a la otra app, «BolsaSanidad».

## De dónde salen los datos (importante)

- La única fuente pública es el buscador de la GVA: `https://svsiscv.san.gva.es/btt-consulta/pages/index.xhtml?idioma=es&version=0` → «Consulta de la situación de los candidatos…» (`request=getListadoSituacionCandidatoIntervalo`; el `param` cambia con cada publicación, por eso se lee el enlace desde la portada). No hay PDF, Excel ni datos abiertos de estas listas (comprobado el 18/11/2026).
- Formulario PrimeFaces 6: tres `selectOneMenu` (categoría, turno `O`/`P`, departamento) que se eligen con `widget.selectValue(código)`, y tres campos de texto (primer apellido, segundo apellido, nombre).
- Está protegido con **Cloudflare Turnstile** y cada consulta necesita su propio token.

**Reglas que no se cambian:**
1. La consulta la hace el **navegador real del móvil de cada usuario** (complemento `Navegador`), oculto detrás de la app, solo con **sus propios datos**. No se cambia el User-Agent ni se imita nada.
2. **Nunca** se intenta saltar, resolver o esquivar Turnstile, ni se consulta desde servidores, GitHub Actions o scripts. Si la verificación no se resuelve sola, se enseña al usuario (`Navegador.mostrar`) y la resuelve él.
3. De cada lista solo se guarda en el móvil **la fila del usuario y recuentos** (activos, desactivados, no disponibles delante). Nunca nombres de otras personas. No hay buscador de terceros.
4. La app dice siempre que es no oficial y que los datos vienen de la consulta pública de la Conselleria.

## Dónde está el código

- `www/index.html` → toda la app (HTML/JS/CSS). **Copia idéntica** en `android/app/src/main/assets/public/index.html` (el workflow de APK lo comprueba con `cmp`).
  - `paginaGVA()` se inyecta en la página de la GVA y define `window.__mb` (lista, listo, elegir, escribir, verificado, enviar, leer).
  - `actualizar()` recorre los departamentos del perfil; `resumir()` calcula los recuentos (por nombre, por número de puesto o, sin identificar, resumen de la lista); `demo()` da datos de ejemplo en la vista previa del ordenador.
  - Cada búsqueda guarda un registro de pasos con segundos (`paso()`, «Detalles de la última búsqueda» en la app). La opción «Ver la web de la GVA mientras busca» deja el navegador visible para pruebas.
- `android/app/src/main/java/es/mjtbapps/mibolsa/NavegadorPlugin.java` → complemento Android (WebView detrás de la app). Métodos: `abrir`, `ejecutar` (devuelve el resultado como texto JSON), `mostrar`, `ocultar`, `cerrar`; evento `cerrado`. Solo abre URLs de `https://svsiscv.san.gva.es/`.
- `ios-native/BolsaNative/…/NavegadorPlugin.swift` → el mismo complemento en iPhone (WKWebView). `ios-native/prepare.py` lo añade al proyecto que genera Capacitor en GitHub.

## Cómo se compila

- **No se compila en local**: el iMac solo tiene Java 17 y Capacitor 8 pide Java 21; no hay Node ni Xcode.
- APK: `.github/workflows/apk.yml` (artefacto `mi-bolsa-apk`). Firma fija opcional con `MIBOLSA_KEYSTORE_B64` y `MIBOLSA_KEYSTORE_PASSWORD`.
- iPhone: `.github/workflows/ios.yml` (a mano) → TestFlight, con los secretos `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8` (los de OpoAlert). Antes hay que crear la app con el bundle `es.mjtbapps.mibolsa` en App Store Connect.
- Alternativa si los Mac de GitHub están saturados: **Codemagic** (`codemagic.yaml`, app GVA-SALUT en codemagic.io, workflow «Mi Bolsa → TestFlight», grupo de variables `opoalert_ios` con las 3 claves ASC). Número de compilación = 101 + número de Codemagic (desde el 07/12/2026; la 125 se subió desde GitHub).
- **Google Play**: `.github/workflows/aab.yml` (a mano) → artefacto `mi-bolsa-aab`, firmado con la clave de subida. Clave y contraseña en `~/MiBolsa-claves/` del iMac (fuera del repo; guardar copia): `mibolsa-play-subida.jks`, `.b64` y `play.properties`. Secretos `MIBOLSA_PLAY_KEYSTORE_B64` y `MIBOLSA_PLAY_PASSWORD`. versionCode = 1000 + número de ejecución.
- Claude no hace push: commits en local y el usuario sube con GitHub Desktop.

## Estado (19/11/2026)

- Funciona en iPhone (TestFlight, grupo interno «Pruebas»): encuentra a la persona por nombre, lee su puesto y cuenta quién tiene delante (consulta con nombre → puesto; luego lista completa en su tramo; el puesto se recuerda).
- Las celdas de la GVA en móvil llevan el título de columna dentro («Puesto: 123»): `leer()` lo quita.
- Historial por publicación (`sumarHist`), gráfica de disponibles delante (`grafica`), estimación (`estimacion`) y aviso de novedades dentro de la app (`cambios`/`avisos`). No hay notificaciones con la app cerrada.
- iOS: `runs-on: macos-26`. Los Mac de GitHub se saturan a veces. Los minutos de Actions de repos privados se acaban (presupuesto 0 $): se renuevan el día 1 de cada mes.

## Versión 2 (19/11/2026)

- Perfil con varias bolsas: `perfil = {ap1, ap2, nombre, bolsas:[{id, cat, turno, deps[], puesto}]}`; `datos` por clave `cat|turno|dep` (`clave()`); `migrar()` convierte el perfil antiguo.
- Recuento de todos los de delante: `consultarDep` salta al tramo del puesto (`irATramo`) y cuenta los tramos anteriores (`__mb.rangos()`); `alcance` = 'todo' o 'tramo'.
- Al abrir: si hay datos de más de 6 h se actualiza; si no, `comprobarPublicacion()` (como mucho cada hora) y actualiza si hay publicación nueva.
- Idiomas: `T.es` / `T.va` y `t(clave, …)`. Modo oscuro con `prefers-color-scheme`.
- Buscador de categoría/departamento: hoja inferior `hoja()`.
- Complemento Navegador: métodos nuevos `widget` (Android: `BolsaWidget`; iPhone: sin widget todavía) y `compartir` (imagen PNG de «Mi situación», FileProvider en Android).

## Versión 3 (19/11/2026)

- Actividad de la bolsa: consulta de nombramientos (`consultarNombramientos`, último mes, por categoría, como mucho cada 7 días). `__mb.tablaSinNombres()` quita las columnas de nombres en la propia página: solo se guardan recuentos por departamento y tipo (`store 'actividad'`).
- Predicción por tipo (largos = vacantes/interinidades, cortos = resto) en cada tarjeta; comparación de departamentos (`comparar`).
- Penalizaciones (`consultarPenalizaciones`, por dirección territorial V/A/C/Y, una vez por publicación): `__mb.buscarYo()` devuelve solo la fila propia.
- Tablón oficial, próxima publicación (días 1 y 15), calculadora de baremo (`calcBaremo`: Orden 4/2019 y Decreto 76/2024, cifras del DOGV; sin difícil cobertura).
- Widget de iPhone: `ios-native/BolsaWidget` + `add_widget.rb` (gema xcodeproj) en `ios.yml` (entrada `widget`, por defecto sí). Grupo de apps `group.es.mjtbapps.mibolsa` y App ID `es.mjtbapps.mibolsa.BolsaWidget` creados en developer.apple.com. El archivado ya no fuerza `PRODUCT_BUNDLE_IDENTIFIER` (lo pone Capacitor) para no pisar el del widget.
- Pendiente de comprobar en móvil: columnas reales de la tabla de nombramientos y de penalizaciones (salen en «Detalles de la última búsqueda»).

## Versión 4 (19/11/2026)

- Avisos con la app cerrada, sin servidor: método `avisos` del complemento Navegador (iPhone: `UNUserNotificationCenter`; Android: `AvisoReceiver` con AlarmManager, reprograma al reiniciar). `programarAvisos()` manda días 1 y 15 a las 8:00 (antes 10:00; 16/12/2026 para llegar antes que otras apps; Android `setAndAllowWhileIdle`) (6 meses) y cada plazo el día antes y el mismo día. Interruptor en Ajustes (`avisosOn`).
- Explicación de cada situación: tocar la etiqueta → `explicarSit()` (hoja `#info`).
- Plazos que apunta la persona (`store 'plazos'`) en la pestaña Bolsa (`plazosCard`).
- Anuncios **AdMob** activados (`@capacitor-community/admob` 8.3.0). Apps «Mi Bolsa Sanidad» en AdMob: iPhone `ca-app-pub-1535697166232113~5672043661`, Android `~4767202281`; bloques Banner, Intersticial y Apertura (ids en `ADS` de index.html). Banner encima de las pestañas, apertura siempre al abrir, intersticial como mucho cada `cadaMin` (2) minutos al acabar una búsqueda o al cambiar de pestaña; `store 'premium'` los quita. Consentimiento UE (UMP) y permiso de seguimiento en iPhone antes de cargar anuncios.
  - Android: el complemento va copiado en `node_modules/@capacitor-community/admob` (en git, como `@capacitor/android`), incluido a mano en `capacitor.settings.gradle`, `app/capacitor.build.gradle` y `MainActivity`; id de app en el manifiesto.
  - iPhone: lo añade `npx cap add ios` desde package.json; `prepare.py` pone `GADApplicationIdentifier`, SKAdNetwork y `NSUserTrackingUsageDescription`.
  - Falta: mensaje de consentimiento (RGPD) creado en AdMob → Privacidad y mensajes; añadir las tiendas cuando se publique.
- Búsqueda: 1 minuto por departamento (+2 si sale la casilla de Cloudflare), 4 minutos en total, botón Cancelar; si falla se guarda `fallo` y no se repite sola.

## Versión 5 (20/11/2026)

- Inicio: «Tu quincena» (`quincenaCard`, compara los dos últimos puntos de `hist`). Evolución: simulador (`simuladorCard`/`enlazarSimulador`).
- Bolsa, en este orden: penalizaciones + NO LOCALIZABLE (`lista.noloc`, store `noloc`, reutiliza `consultarPenalizaciones`), actividad con duración/tipos/jornada de los contratos (`dur`, `tipos`, `jor`), ranking de departamentos (`rankingCard`, media de `actividad.hist`), «Mis puntos» (store `puntosOf`, los apunta la persona: la consulta pública no da puntos), plazos, información oficial.
- «¿No está tu categoría? Pídelo»: correo a mjtbapps@gmail.com (`pedirUrl`) en la hoja de búsqueda y en Ajustes.
- Pendiente de comprobar en móvil: columnas de inicio/fin/jornada de nombramientos y el filtro de la consulta NO LOCALIZABLE (salen en «Detalles de la última búsqueda»).

## Vacantes (20/11/2026)

- Tabla de nombramientos de la GVA con letras: Turno O/P, TNom A/C/I/S (I = interinidad, vacante), B (breve), Jor A/N/P (`TNOM`, `JORN`). La columna TNom ya no se quita como si fuera un nombre.
- `consultarNombramientos` devuelve `vac {O, P, otro, lista:[{dep, turno, pos, ini}]}` y `porDep[d].vac`; `vacBloque()` en la tarjeta de actividad: vacantes por turno ordinario / promoción interna y posición más alta con vacante en tus departamentos.

## Menú (20/11/2026)

- Pestañas: Inicio · Bolsa · Evolución · Mi zona · Ajustes (`PESTANAS`). Mi zona: Mis bolsas, Baremo, Mis puntos, Plazos. Ajustes: idioma, apariencia (`store 'tema'` auto/light/dark → `data-theme`, `ponerTema()`), avisos, información oficial, registro.

## Actividad por turno (20/11/2026)

- La consulta de nombramientos solo tiene el desplegable de categoría: trae los dos turnos juntos (columna TURNO O/P). Se consultan los últimos meses que ofrece la GVA (hasta 3, `__mb.elegirMes(i)`), una consulta por mes. `resumirNomb()` da el último mes y `act[cat].tres` (los 3 juntos). Tarjeta: botones «Último mes» / «Últimos 3 meses» (`store 'actPer'`), fichas por turno (`fichasTurno`) y una caja por departamento.

## Situaciones y Mi zona (21/11/2026)

- `grupoSit()` según la lámina de situaciones (Orden 4/2019): disponibles; activos (trabajando); `oferta` = bloqueados/reservados; desactivados (también de oficio); noDisp = no disponible, penalizado, suspendido, no localizable. `especial` cuenta aparte a quien lleva «ESPECIAL» (también está en su grupo). «Delante de ti»: 6 casillas y botón ⓘ (`explicarTodas()`); `clavesSit()` explica la situación propia.
- Mi zona: `misDatosCard()` con los datos de búsqueda a la vista. Tras guardar datos o acabar una búsqueda se vuelve a Inicio. El buscador `hoja()` se abre a pantalla completa desde arriba (el teclado no tapa la lista).
- Pendiente: confirmar si existe «disponible especial» en promoción interna; si no, ocultar ⭐ en bolsas de turno P.

## Premium (20/11/2026)

- Pago único **3,99 €** que quita los anuncios (sin más funciones por ahora). Producto `mibolsa_premium` (no consumible / producto integrado único) en App Store Connect y Play Console.
- Compras propias en el complemento Navegador, sin librerías de terceros: `premiumEstado` ({premium, fiable, precio}), `premiumComprar`, `premiumRestaurar`. Android: Play Billing 8.0.0 (Play exige 8 o más) (`app/build.gradle`); iPhone: StoreKit 2.
- Play Console: producto único `mibolsa_premium` (opción de compra `sin-anuncios`) activo, 3,99 € en España (base 3,30 + IVA). Play exige Play Billing ≥ 8.
- App Store Connect: no consumible `mibolsa_premium` (id Apple 6837285314), 3,99 € base España, todos los países, nombre «Sin anuncios para siempre». La primera compra se revisa junto con una versión de la app («Añadir a revisión»). Captura de revisión: `tienda/premium-revision.png`.
- JS: `premiumCard()` en Ajustes, `premiumComprobar()` al abrir antes de los anuncios (si Google dice que ya no está comprada, quita `store 'premium'`), `quitarAnuncios()`.

## Google Play (20/11/2026)

- App creada en Play Console (cuenta MJTB Apps, id de app 4974091835764455131), «Mi Bolsa Salut», categoría Economía, 18+, PEGI 3. Declaraciones hechas (anuncios, ID de publicidad, seguridad de datos: datos de AdMob + nombre, que se envía solo en la consulta y es opcional).
- Prueba cerrada «Alpha»: España, lista «Testers OpoAlert», versión 1001 (1.0.1) enviada a revisión el 20/11/2026. Después: 12 testers durante 14 días y pedir producción.
- Gráficos de la ficha: icono 512, gráfico 1024×500 y capturas 1080×1920 hechas con Chrome sin ventana sobre `demo()` (ancho mínimo de Chrome sin ventana: 500 px CSS).

## App Store (25/11/2026)

- **Enviada a revisión el 25/11/2026**: versión 1.0 (compilación 114, Codemagic) + Premium `mibolsa_premium`. Publicación automática al aprobarse. GitHub Actions de iOS falla desde el 19/11: compilar con Codemagic.

- App «Mi Bolsa Salut» (id Apple 6836445682), versión 1.0 (`MARKETING_VERSION=1.0` en ios.yml y codemagic.yaml). Gratis, 175 países, 4+, Productividad/Utilidades, publicación automática tras aprobarse.
- Ficha, notas para el revisor y capturas 1290×2796 en `tienda/appstore/`. La descripción no puede llevar emojis (no se guarda). Privacidad de la app publicada (nombre: funcionalidad; AdMob: ubicación aproximada, ID del dispositivo y datos de publicidad con seguimiento, interacción, errores y rendimiento).
- Disponible en 174 países (sin China continental: pide documentos de seguridad y AIGC). Capturas de iPad 13" (2064×2752) en `tienda/appstore/ipad/`, obligatorias porque la app es universal.
- AdMob: mensaje RGPD «Mi Bolsa - RGPD» publicado (19/11).
- En App Store Connect, escribir con el teclado y pulsar Guardar de verdad: los valores puestos por JavaScript no se guardan.

## Pendiente

- **Play rechazó la 1008 dos veces (22 y 24/11/2026) por «Misleading Claims»: falta el enlace a la fuente oficial.** Arreglado: descripción con aviso y fuentes (`tienda/play-descripcion.txt`) y, dentro de la app, `fuenteOficial()` en el pie de todas las pantallas (aviso de no oficial + enlaces a svsiscv.san.gva.es y san.gva.es). Hay que subir una versión nueva (1009). **25/11/2026: Play rechazó la 1009 citando la descripción antigua (la ficha nueva no estaba aprobada aún). El usuario quitó «(GVA)» de la descripción breve y reenvió los 15 cambios. Si vuelve a pasar: apelación (5–8 días).**
- **Android congelado (21/11/2026):** no subir más versiones a Play hasta que Google apruebe la 1008 (cada envío reinicia la revisión). Los cambios se prueban en iPhone y se juntan en una sola versión de Android después.

- Contar también a la gente de tramos anteriores (puestos > 200): una consulta más por tramo.
- Varias bolsas (categorías/turnos), widget, valenciano.
- Icono y nombre definitivos; página de privacidad y fichas para publicar.

## AdMob iOS (25/11/2026)

- App publicada en la App Store. En AdMob ya está enlazada con la tienda, pero no se ha podido verificar porque la ficha no tenía web de desarrollador. `app-ads.txt` está bien en `mjtbapps.github.io`. Versión **1.0.1** (`MARKETING_VERSION`) preparada: al enviarla, poner como URL de marketing `https://mjtbapps.github.io/GVA-SALUT/privacidad.html`; cuando esté publicada, pulsar «Buscar actualizaciones» en AdMob.
- El repo no se renombra de momento (las URL de Pages no redirigen).
- 26/11/2026: iPhone 1.0.1 (compilación 115) enviada a revisión de Apple. Android: Google aprobó la ficha y la prueba cerrada (ya deja mandar el enlace a los testers); AAB 1010 subido a «Alpha». Se acaba la congelación de Android. Falta: 12 testers durante 14 días y luego pedir producción.

## AdMob iOS sin verificar (28/11/2026)

- iPhone 1.0.1 publicada con URL de desarrollador `https://mjtbapps.github.io/GVA-SALUT/privacidad.html`; `https://mjtbapps.github.io/app-ads.txt` correcto. Aun así AdMob dice «No hemos podido verificar» (aún no ha leído la ficha nueva; hasta 24 h). Mientras: «Serv. anuncios limit.» y en iPhone casi no salen anuncios. Bloques iOS (apertura/banner/intersticial) coinciden con `ADS` y sin límites.
- Hacer: pulsar «Buscar actualizaciones» en AdMob → Mi Bolsa Salut (iOS) → Verify app una vez al día; luego AdMob la revisa (1–3 días). Android (`Mi Bolsa Sanidad`): al enlazar tienda elegir «Añadir a una aplicación de AdMob» (no crear otra); solo se verificará en producción.

## Búsqueda más rápida y fecha (28/11/2026)

- Primera búsqueda (sin puesto sabido): una sola consulta de lista completa y se busca la fila propia tramo a tramo (`filaMia`, `consultarDep(…, buscar=true)`), contando los tramos anteriores. Si no aparece, se prueba la consulta con nombre como antes. Ahorra una verificación de Cloudflare por departamento.
- «Actualizado» no cambiaba si no había publicación nueva (se saltaba sin tocar `fecha`): ahora pone `prev.fecha = Date.now()`.
- 28/11/2026: AdMob sigue sin verificar la iOS. Única diferencia con Chivato/OpoAlert: la URL de marketing apuntaba a un archivo (`…/GVA-SALUT/privacidad.html`). Versión **1.0.2** (`MARKETING_VERSION`) con URL de marketing `https://mjtbapps.github.io/GVA-SALUT/` (nueva `docs/index.html`). La compilación 116 (1.0.1) falló: Apple no acepta más compilaciones de una versión ya aprobada.
- 28/11/2026: compilación **117** (1.0.2) subida con Codemagic. Versión 1.0.2 creada en App Store Connect con URL de marketing `https://mjtbapps.github.io/GVA-SALUT/` y notas. Falta asociar la 117 y que el usuario la envíe a revisión.

## Quincena y perfiles (28/11/2026)

- «Tu quincena»: hasta qué número han llamado en el último mes en tu turno (`maxT` por turno en `resumirNomb`, usado por `nombDep`) frente a tu puesto, y balance de la gente de delante por situación (`hist` guarda también `of` = bloqueados). `nombDep` ahora reconoce el turno como letra O/P (antes una bolsa P contaba 0 nombramientos).
- Perfiles (columna PERFILES de la lista de situación): `contar()` cuenta por perfil (`per`, solo recuentos por nombre de perfil), `resumir()` guarda `perDelante` [{p, n, d}] con tus perfiles; `perBloque()` en la tarjeta. `leer()` separa con comas los perfiles de una celda (<br>, bloques). El registro apunta «Perfiles en este tramo».
- Pendiente de comprobar en móvil: formato real de la columna de perfiles y que el nº de los nombramientos es el mismo puesto que el de la lista de situación.
- 28/11/2026: compilación **118** (1.0.2, Codemagic #18) con quincena y perfiles. Se quitó la 117 de revisión y se envió la 1.0.2 con la 118 (novedades actualizadas). Pendiente de revisión de Apple.
- 29/11/2026: la 1.0.2 ya se descarga, pero los datos públicos de Apple (iTunes lookup) siguen dando 1.0.1 y la URL antigua; AdMob sigue sin verificar. Reintentar «Buscar actualizaciones» cuando el lookup muestre `sellerUrl` = `…/GVA-SALUT/`.
- 30/11/2026: Apple ya da 1.0.2 y sellerUrl `…/GVA-SALUT/`, pero AdMob sigue sin verificar. Enviado formulario al soporte de AdMob (incidencia **5-4133000042193**, respuesta en ~2 días hábiles a mjtbapps@gmail.com).

## Anuncios iPhone sin complemento (04/12/2026)

- AdMob aprobó la app iOS («Lista»), pero en iPhone no salía ningún anuncio: el diagnóstico (Ajustes → «📣 Anuncios: diagnóstico», `adLog`) decía «sin complemento». Causa: la copia de `node_modules/@capacitor-community/admob` que está en git es solo Android, `npm install` no la reinstala y `cap sync ios` no la mete en el proyecto (ninguna versión de iPhone ha llevado AdMob). Arreglo: `rm -rf` de esa carpeta antes de `npm install` en codemagic.yaml e ios.yml; `prepare.py` falla si AdMob no está en `packageClassList`.

## Versión definitiva de la 1.0.3 (04/12/2026)

- Ajustes ya no enseña «Anuncios: diagnóstico» ni los «Detalles de la última búsqueda/actualización» (se siguen guardando `adsLog`, `registro`, `registroBolsa`).
- Estimaciones: `datosEst(h)` exige 3 publicaciones y 30 días (`MIN_PUB`, `MIN_DIAS`); si no, «Necesitamos un mes de datos… hacia el {fecha}» (`faltaMes`). Lo usan `estimacion`, `ritmoMes`, `prediccion`, `comparar` y el simulador. Más de 10 años (`MAX_MESES`) → «Más de 10 años al ritmo actual» (también en `enMeses`).
- Cloudflare: `verificacion()` inyecta el estilo `#mbCf` (solo se ve `#turnstileTarget` y una cabecera `cfCab`) antes de `NAV.mostrar` y lo quita al acabar; sin `#turnstileTarget` se ve la página entera. Solo presentación.
- Primera búsqueda: hoja `info` con el aviso de la casilla (store `cfAviso`).
- 04/12/2026: iPhone **1.0.3 (compilación 122, Codemagic #22)** enviada a revisión de Apple. Android **1011 (1.0.11)** subida a la prueba cerrada «Alpha» y enviada a revisión de Google.

## Actualizaciones y valoración (04/12/2026, para iPhone 1.0.4)

- Complemento Navegador: métodos nuevos `version` ({version, build}), `actualizacion` ({hay, version}; iPhone: lookup de iTunes `bundleId` + `country=es` desde Swift; Android: Play In-App Updates `com.google.android.play:app-update:2.1.0`), `tienda` (abre la ficha: App Store id 6836445682 / `market://details`) y `valorar` (iPhone `SKStoreReviewController`; Android Play In-App Review `com.google.android.play:review:2.0.2`).
- JS: `comprobarVersion()` al abrir (4 s después, como mucho una vez al día, store `verComp`) → hoja `info` con «Actualizar». `pedirValoracion()` al acabar bien una búsqueda: desde la 3.ª (`busqOk`), 3 días tras la instalación (`instalada`) y como mucho cada 120 días (`valorada`). La tienda decide si enseña la hoja.
- `MARKETING_VERSION=1.0.4` en ios.yml y codemagic.yaml. Sin probar en móvil (no se compila en local).
- 04/12/2026 (después): se retiraron la 1.0.3 (122) y la 1011 de revisión. Enviadas en su lugar iPhone **1.0.4 (compilación 123, Codemagic #23)** (la versión 1.0.3 de App Store Connect se renombró a 1.0.4) y Android **1012 (1.0.12)** en «Alpha», con aviso de actualización y petición de valoración.

## Rechazo 1.0.4 por la compra en iPad (04/12/2026)

- Apple rechazó la 1.0.4 (123), guía 2.1(a): en un iPad Air (iPadOS 27.2) no pudieron hacer la compra Premium. El producto `mibolsa_premium` está «Aprobada» y el acuerdo de apps de pago está activo. Arreglo en `premiumComprar` (Swift): la hoja de compra se abre con `purchase(confirmIn: windowScene)` (iOS 17+, necesario en iPad) y, si la App Store no devuelve el producto, se reintenta una vez con un mensaje claro. Falta compilar (124), probarlo en TestFlight y reenviar con una respuesta al revisor.
- 04/12/2026: compilación 124 compilada y la 1.0.4 (124) reenviada a revisión, con la explicación en las notas para el revisor.

## Mi zona y búsqueda más rápida (07/12/2026)

- Mi zona, en este orden: tus datos de búsqueda, «Gestiones de la bolsa» (`gestionesCard`: activación/desactivación y disponible para vacantes en san.gva.es), «Mi nómina» (`nominaCard`, nomina.san.gva.es), Mis puntos, Plazos, Baremo. Enlaces externos: la app no lee ni guarda nada.
- Primera búsqueda: otra vez primero la consulta con tu nombre (un resultado = puesto y situación) y se enseña enseguida (`temprano` → `datos[k].contando`); después la lista completa salta a tu tramo y cuenta los anteriores con una barra fina arriba (`enFondo`, `#fondo`, con Cancelar). Si no apareces por nombre, se busca tramo a tramo como antes. Con puesto sabido, `alTenerte` también enseña el resultado antes de contar los tramos anteriores. Cuesta una verificación de Cloudflare más (normalmente sola) a cambio de ver el resultado mucho antes.
- Precarga (`precargar()` al abrir `pantallaPerfil`): la portada y el formulario de la GVA se cargan ocultos mientras la persona escribe; `actualizar`/`consultarDep` los reutilizan si tienen menos de 4 min. No toca Turnstile.
- Sin probar en móvil. Android: juntar con la próxima versión.

- 07/12/2026: Apple ya aprobó la 1.0.4 (124). La compilación de iPhone en GitHub vuelve a funcionar (firma y subida); `ios.yml` tiene la entrada `build` (número de compilación). Siguiente versión: **1.0.5** (`MARKETING_VERSION`).
- 07/12/2026: 1.0.5 (125) subida a TestFlight desde GitHub. Después: avisos «Antes de empezar» (Cloudflare) y «Nueva versión» como ventana centrada (`info(…, centro=true)`, clase `centro`, botón `main grad` con los colores de la app y «Ahora no»), porque el banner del anuncio tapaba la hoja de abajo.
- 07/12/2026: pestaña Bolsa en segundo plano: `actualizarExtras` ya no bloquea (barra `enFondo(true, actBolsa)`), orden penalizaciones → NO LOCALIZABLE → actividad, cada tarjeta se repinta al llegar (`repintarBolsa`), el último mes de nombramientos se enseña antes (`alPrimerMes`, guardado con `fecha: 0` hasta tener los 3), tarjetas «Cargando…» (`cargandoCard`, `extrasEnCurso`). Tras una búsqueda correcta se actualiza Bolsa sola si tiene más de 12 h (`extrasAuto(true)`).
- 07/12/2026: cabecera de Bolsa como la de Inicio (línea «Actualizado» + botón pequeño `bExtra`). Nota discreta bajo «Mi nómina» (`nomLenta`): el servidor de nomina.san.gva.es (campusvirtual.chguv2) contesta a ratos en 0,2 s y a ratos tarda 40 s o más.
- 07/12/2026: iPhone **1.0.5 (compilación 127, Codemagic)** enviada a revisión de Apple, publicación automática. Novedades: búsqueda más rápida, Bolsa en segundo plano, accesos de Mi zona (gestiones y nómina), avisos centrados. Android: estos cambios aún no subidos a Play.
- 07/12/2026: Android **1013 (1.0.13)** subida a la prueba cerrada «Alpha» y enviada a revisión de Google (mismos cambios que iPhone 1.0.5).

## 1.0.6 (09/12/2026)

- `MARKETING_VERSION=1.0.6` en ios.yml y codemagic.yaml. Cambio: «+ Añadir otra bolsa» empieza sin departamentos (antes copiaba los de la anterior).
- Publicación: los workflows solo suben a TestFlight; el envío a revisión y la opción «Publicar automáticamente esta versión» se eligen en App Store Connect (siempre automática, sin esperar confirmación).
- 09/12/2026: iPhone **1.0.6 (compilación 128, Codemagic #27)** enviada a revisión de Apple, publicación automática tras aprobarse. La 1.0.5 ya estaba publicada. Android: el cambio va con la próxima versión.
- 09/12/2026: Android **1014 (1.0.14)** (GitHub Actions run 14, commit e682e8a) subida a la prueba cerrada «Alpha» y enviada a revisión de Google (1013 ya estaba publicada). Copia del AAB en `~/Desktop/MiBolsa-AAB/mi-bolsa-1014.aab`.

## Producción en Google Play (12/12/2026)

- Google concedió el acceso a producción. Versión de producción **1014 (1.0.14)** con lanzamiento completo, en todos los países (177 + «resto del mundo»), aprobada y **publicada el mismo 12/12/2026** (https://play.google.com/store/apps/details?id=es.mjtbapps.mibolsa).
- 12/12/2026: en AdMob, la app Android «Mi Bolsa Sanidad» (~4767202281, la misma de siempre) enlazada con la ficha de Google Play `es.mjtbapps.mibolsa` y verificada. AdMob la revisa (2–3 días); mientras, «Serv. anuncios limit.».

## Celebración y animación de entrada (12/12/2026, para iPhone 1.0.7 / Android 1015)

- Animación de entrada (`#splash`, ~2 s: logo con rebote, nombre y subtítulo `spSub`) solo al abrir la app de cero. El anuncio de apertura espera a `splashListo`.
- Celebración al acabar una búsqueda con publicación nueva (`celebracion()` por bolsa, `mostrarCelebracion()` enseña la mejor): pasa a activo (nivel 4), 0 disponibles delante (3), cruza un hito 100/50/25/10/5 (2), o ≥5 disponibles menos delante (1). Una vez por publicación y bolsa (store `celebrado`). Ventana centrada con confeti (`confeti()`, canvas), «Compartir mi avance» y vibración (`vibrar` del complemento: iPhone `UINotificationFeedbackGenerator` .success, Android `Vibrator` + permiso `VIBRATE`). Ese día no sale el intersticial ni la petición de valoración. Interruptor en Ajustes (`celebrarOn`).
- Sin probar en móvil (vibración y animación real).
- 12/12/2026: iPhone **1.0.7 (compilación 129, Codemagic #28, commit 355dcb2)** subida a TestFlight. Falta probarla y enviarla a revisión en App Store Connect.

## Suspensión de AdMob y anuncios de prueba (13/12/2026)

- AdMob suspendió la cuenta 29 días por clics inválidos (clics de los testers en anuncios reales). Recurso: lo envía el usuario desde AdMob.
- **Desde ahora las versiones de prueba solo llevan anuncios de prueba de Google** (`PRUEBAS`, `ADS_PRUEBA`, `isTesting`, `initializeForTesting`). iPhone: el método `version` del complemento devuelve `pruebas` (recibo `sandboxReceipt` de TestFlight, o DEBUG); el mismo binario en la App Store da anuncios de verdad. Android: `apk.yml` siempre de prueba; `aab.yml` tiene la entrada `pruebas` (por defecto `si` = Alpha). **Para producción de Play hay que compilar otro AAB con `pruebas = no`**: no promocionar a producción un AAB de la Alpha.

## Aviso a las 8:00 (16/12/2026)

- Aviso de publicación a las 8:00 (antes 10:00) y Android `setAndAllowWhileIdle`. iPhone **1.0.7 (compilación 130, GitHub ios.yml)** enviada a revisión de Apple el 16/12/2026 (publicación automática). Android: AAB **1016** (`pruebas=no`) en producción y **1015** (`pruebas=si`) en «Alpha», enviados a revisión de Google el 16/12/2026 (copias en `~/Desktop/MiBolsa-AAB/`).

## Premium ampliado (16/12/2026, sin publicar)

- Premium (mismo producto `mibolsa_premium`, 3,99 €) ahora incluye: sin anuncios, bolsas y departamentos sin límite (gratis `LIM` = 2 bolsas y 2 departamentos por bolsa; lo que ya tenía la persona se conserva, solo se limita añadir), historial y gráfica completos (gratis: últimos 3 meses, `TRES_MESES`), rango de fechas en la estimación (`rangoEst`), widget (gratis: el widget pide hacerse Premium) e informe completo como imagen (`imagenInforme`/`compartirInforme`, botón en Evolución).
- `esPrem()` (sin compras nativas, en el ordenador, se ve todo), `pedirPremium(motivo)` (ventana centrada con la lista `premLista`).
- No hecho: aviso de cambio de puesto con la app cerrada (haría falta consultar en segundo plano y Turnstile no se puede enseñar ahí).
- No publicar en notas de tienda la hora de los avisos (información para la competencia).
- 16/12/2026: Premium ampliado compilado: iPhone **1.0.8 (compilación 131, GitHub)** en TestFlight (sin enviar a revisión) y Android **1017** (`pruebas=si`) subida a «Alpha» y enviada a revisión de Google (copia en `~/Desktop/MiBolsa-AAB/mi-bolsa-1017-alpha.aab`). Falta probar en móvil el camino gratis (límites, 3 meses, widget) y la compra.

## Categorías nuevas (19/12/2026)

- Añadidas 0251 Psicólogo/a General Sanitario/a (bolsa extraordinaria del 14/12), 1007 y 1455 (ingenierías A1-S05). Comparado con el desplegable de la GVA: 140 categorías, todas en `CATS`. No hay bolsas de educador/a en Sanidad.
- 19/12/2026: iPhone **1.0.8 (compilación 132, GitHub)** enviada a revisión de Apple el 19/12/2026 (publicación automática). Android **1018** (`pruebas=no`) en producción y **1019** (`pruebas=si`) en «Alpha», enviadas a revisión de Google (copias en `~/Desktop/MiBolsa-AAB/`).

## Cierre al abrir en Android 15 o más (29/12/2026)

- Síntoma: instalación nueva, la app se cierra justo tras la animación de entrada (reseña negativa y avisos). Afecta a las versiones 1013 a 1019 (desde la precarga del 07/12/2026). Quien ya tenía perfil guardado no lo sufre al abrir. En Android 14 o menos no se cierra, pero el banner quedaba oculto detrás de la app.
- Causa: `precargar()` creaba el navegador oculto como primera vista de la pantalla y AdMob cuelga el banner del primer hijo, que tiene que ser el `CoordinatorLayout` de Capacitor → `ClassCastException` al medir.
- Arreglo: `NavegadorPlugin` añade la capa al final y la manda atrás con `setTranslationZ(-1)` (**no volver a usar `addView(capa, 0)`**); `BannerExecutor` (copia en `node_modules`) busca el `CoordinatorLayout`. Si se actualiza el complemento de AdMob, el primer arreglo basta.
- Probar siempre en Android como **instalación nueva** (sin perfil) y en Android 15 o más. En el iMac se puede: copia del proyecto con `VERSION_21` → `VERSION_17`, `./gradlew assembleDebug`, `ANDROID_HOME=~/Library/Android/sdk`, emulador `opoalert16 -read-only`.
