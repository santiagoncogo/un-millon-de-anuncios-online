# Cuenta guardada sin conexión — Windows 0.3.0

Windows presenta una copia de lectura de la cuenta, sus anuncios, solicitudes y reservas cuando el servidor ha proporcionado esa información. Los borradores editables y la cola de envíos siguen siendo datos locales independientes. Una copia de cuenta no inicia sesión, no renueva permisos y no autoriza publicaciones.

## Compatibilidad con el proyecto Android

`src/account-snapshot.ts` admite la respuesta V1 utilizada por el puente Windows existente y el contrato V2 `account_schema: 1` del proyecto Android 1.4.2. La validación V2 se basa en `AccountSnapshot.java`, `AccountFreshness.java` y el fixture `account-backend-wire65.json` recuperados del código fuente Android. El fixture se incluye sin modificaciones en `tests/fixtures/account-backend-wire65.json`.

V2 exige el propietario esperado, cuatro secciones (`profile`, `listings`, `requests`, `bookings`), marcas de tiempo enteras y un intervalo de actualización de 900 segundos. Cada colección tiene como máximo 40 registros. Una respuesta incompleta debe indicar `complete: false` y contener exactamente 40 registros. Se conservan los estados `ready`, `unavailable` y `unsupported` sin confundir una sección ausente con una lista vacía confirmada.

El adaptador valida identificadores, tipos de publicación, estados y límites de texto. Descarta propiedades ajenas al contrato, incluidos posibles tokens o campos adicionales. Sólo acepta enlaces públicos del mismo origen para registros publicados; los registros privados o pendientes no pueden incluir una URL pública aparente. No se conservan duplicados dentro de una colección.

## Frescura y errores

Cada sección conserva su fecha real de recepción. El indicador de sincronización general de la aplicación no modifica esa fecha.

- `fresh`: copia recibida dentro del intervalo previsto y con un reloj compatible.
- `stale`: ha transcurrido el intervalo de 15 minutos.
- `unknown`: no se conoce la fecha de descarga, el reloj retrocedió o las marcas del servidor y del dispositivo difieren demasiado.
- `never`: todavía no se ha recibido esa sección.

En V2, una diferencia de más de cinco minutos entre el reloj del servidor y la recepción local produce frescura desconocida. La fecha de V1 representa la recepción local porque ese contrato no proporciona la misma prueba temporal del servidor. Las colecciones anteriores a esta versión, sin fecha verificable, se muestran con frescura desconocida.

Un error de red, una respuesta de autenticación rechazada o una sección temporalmente no disponible conserva la última copia válida y sus fechas originales. El estado del intento fallido se muestra por separado. Una lista vacía confirmada por el servidor sí sustituye a la colección anterior. Un contrato malformado se rechaza completo antes de cambiar datos.

## Privacidad y alcance

La estructura normalizada se almacena dentro del perfil cifrado de `Store`, bajo `__offlineAccount`. La vista sólo se devuelve cuando el identificador del perfil coincide con la cuenta activa solicitada. No se migra ni mezcla el contenido privado de otras cuentas.

Que el cliente entienda V2 no significa que el backend V2 esté instalado en producción. La actualización del puente WordPress, las credenciales y cualquier despliegue se informan aparte. Estas vistas tampoco implementan por sí solas sincronización bidireccional de favoritos, cuotas, preferencias de notificaciones ni operaciones de edición remota.

Las pruebas de `tests/account-snapshot.test.cjs` comprueban el fixture Android, V1, secciones parciales, vacío confirmado, propietarios, frescura y cambios de reloj, respuestas malformadas, enlaces, límites, retirada de campos adicionales y persistencia cifrada al reabrir.
