# Páginas públicas completas sin conexión — Windows 0.3.0

`PublicPageCache` descarga una página junto con sus estilos, importaciones CSS, fuentes y recursos gráficos admitidos. Cada página y cada idioma tienen una generación independiente. La interfaz cambia de generación cuando la descarga está completa; una descarga incompleta no sustituye la última copia válida.

Este mecanismo actualiza el contenido público guardado. Los archivos de la primera apertura siguen incluidos en el instalador: 22 páginas, 126 imágenes y un catálogo de 37 anuncios de la captura empaquetada. Que una página se abra sin conexión no significa que sus precios, contadores o disponibilidad sean actuales.

## Publicación atómica y recuperación

1. Se consulta la revisión pública del servidor. Si se suministró una revisión esperada, debe coincidir.
2. HTML y recursos se descargan en un directorio temporal propio. Las solicitudes no incluyen el token de cuenta ni cookies de sesión. Para seleccionar el idioma se utiliza únicamente `Cookie: mv_lang=<idioma>` y la cabecera `X-UMA-Offline-Public: 1`.
3. Se construyen HTML inerte, cabecera, navegación inferior, pie, clases del cuerpo y hojas de estilo separadas con su orden y atributo `media` originales. Los estilos en atributos se convierten en reglas de una hoja local. No se ejecuta JavaScript recibido del sitio.
4. Se consulta de nuevo la revisión. Una variación durante la descarga impide publicar la generación.
5. Se escribe el manifiesto y se cambia atómicamente la referencia a la nueva generación. Se conserva una generación anterior para recuperar una copia completa ante corrupción.

La unidad atómica es **una página con todos sus recursos y un idioma**; no se afirma que todas las páginas del sitio se actualicen en una única transacción. El catálogo de anuncios tiene su propio almacenamiento. Cada copia informa su fecha de captura, idioma de origen y revisión.

Los recursos utilizan direcciones inmutables `uma://app/public/<generación>/<sha256>`. Antes de devolver una página, el servicio comprueba el hash del manifiesto y de todos sus recursos; una imagen dañada también invalida esa generación. El protocolo vuelve a comprobar los bytes solicitados. Si la generación actual está dañada, sólo se devuelve la anterior si está completa. Las rutas arbitrarias, referencias con consulta y nombres de archivo ajenos al manifiesto no se sirven.

## Prueba de contenido público y retiradas

Para guardar HTML se exige una respuesta 200, tipo `text/html`, el marcador exacto **`X-UMA-Public-Cache: 1`** y ausencia de señales privadas. Este marcador coincide con `PublicCachePolicy.java` y `SectionCache.java` del proyecto Android 1.4.2.

- Una respuesta sin marcador, un timeout, una interrupción, un recurso incompleto o una revisión que cambia conserva la copia anterior. No se interpreta la ausencia de prueba como autorización para guardar una página.
- Una respuesta de página 401, 403, 404 o 410, una redirección a una ruta privada, `private`/`no-store`, `Set-Cookie`, `Vary: Cookie`, `Vary: Authorization` o `Vary: *` retira la copia de esa página.
- Un documento de una cuenta conectada, la barra administrativa, una protección por contraseña o una marca privada también retira la copia.
- La retirada se guarda por separado de las generaciones y bloquea esa ruta en todos los idiomas. Una retirada privada no se evita cambiando el selector de idioma. Sobrevive a reinicios y al borrado de caché. La interfaz debe consultarla antes de volver a mostrar la copia incluida en el instalador.
- Sólo una descarga nueva y completa con prueba pública válida permite levantar esa retirada para el idioma comprobado.

Las URLs se restringen al origen oficial. Los recursos descargables deben pertenecer a `/wp-content/` o `/wp-includes/`; se rechazan rutas privadas y respuestas con señales privadas. No se descargan hojas ni imágenes externas. Las referencias externas de CSS se neutralizan; una fuente externa puede usar el respaldo tipográfico del navegador.

## Diseño y contenido activo

PostCSS analiza las hojas separadamente y su parser tolerante corrige cierres omitidos sin mezclar el siguiente bloque de estilos. Las importaciones CSS se mantienen como recursos locales y conservan sus condiciones. Se localizan URLs relativas, fuentes y `image-set`. Los ciclos de importación y profundidades excesivas abortan la generación.

Se eliminan scripts, iframes, objetos, contenido ejecutable, manejadores `on…`, envíos de formularios y valores privados. Los formularios se convierten en contenedores inertes que conservan sus controles de presentación; los campos de contraseña, archivos y campos ocultos se eliminan. Los SVG se limpian y no pueden introducir scripts, `foreignObject` ni recursos externos. Los vínculos normales quedan como acciones explícitas de la aplicación.

El renderer debe precargar las hojas locales y cambiar CSS, cuerpo y cabecera conjuntamente. Las pantallas locales —borradores, ajustes y cuenta— recuperan sus estilos empaquetados. Una imagen de una generación no debe sustituirse por una imagen de otra generación para aparentar una descarga completa.

## Límites de almacenamiento

- Hasta 64 MiB de recursos por generación y 128 MiB transferidos durante una descarga de página.
- Hasta 1.200 archivos de recursos; HTML recibido hasta 6.000.000 bytes y contenido principal saneado hasta 900.000 bytes.
- CSS individual hasta 4.000.000 bytes; imágenes y fuentes individuales hasta 8.000.000 bytes.
- Importaciones CSS hasta ocho niveles; un ciclo se rechaza.
- Hasta cuatro imágenes HTML se procesan a la vez; las referencias repetidas comparten su descarga.
- El límite elegido en Ajustes incluye las generaciones públicas, sus archivos temporales y la caché pública de imágenes. Los borradores, adjuntos, perfiles y recordatorios privados no se borran para liberar ese espacio.
- `Descargar imágenes` desactivado conserva los estilos y fuentes admitidos y sustituye las fotografías por un marcador local vacío.

Los formatos admitidos son PNG, JPEG, GIF, WebP, AVIF, SVG saneado y fuentes WOFF/WOFF2/TTF/OTF. Un recurso requerido con formato no admitido conserva la generación anterior. Las condiciones y límites son deliberados y no equivalen a copiar cualquier recurso de cualquier web.

## Comprobaciones

`tests/public-pages.test.cjs` comprueba descargas completas, cabeceras de solicitud, orden CSS, importaciones, fuentes, imágenes compartidas, saneamiento, reanudación mediante la copia anterior, retiros persistentes, revisiones cambiantes, corrupción, límites, referencias externas, ciclos, recursos parciales, opciones de imágenes y conservación de adjuntos privados.

Estas pruebas utilizan respuestas HTTP controladas y archivos reales. No acreditan que el backend nuevo esté desplegado, ni una actualización completa observada en el sitio de producción. Los resultados nativos del ejecutable se registran por separado en [ACCEPTANCE-0.3.0.md](ACCEPTANCE-0.3.0.md).

Las fuentes y los estilos se sirven desde el mismo origen local que la interfaz. El esquema de datos privados mantiene CORS desactivado; no se habilita lectura entre orígenes para resolver la carga de fuentes. Una prueba Electron abre un origen distinto y comprueba que no puede leer esos recursos ni los adjuntos.
