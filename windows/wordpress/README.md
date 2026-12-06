# Puente WordPress para Un Millón de Anuncios en Windows

El plugin `uma-windows-bridge` conecta el cliente de escritorio con las cuentas y el publicador existentes. **Esta entrega prepara la versión 0.1.1; no se ha desplegado en WordPress.** La comprobación registrada el 4 de diciembre de 2026 correspondía a la versión 0.1.0 instalada: su ruta de estado respondió HTTP 200 y confirmó el complemento offline, el publicador y la tabla de avisos. Esa comprobación histórica no acredita la versión activa hoy. Instalar el ejecutable de Windows no instala este componente en otros sitios: cada despliegue del servidor requiere acceso a WordPress y comprobación de sus dependencias. La autorización y la publicación integradas desde el ejecutable siguen pendientes de una prueba con cuenta real; véase [el registro de aceptación](../docs/ACCEPTANCE.md).

## Dependencias y preparación

- WordPress 6.0 o posterior y PHP 7.4 o posterior.
- HTTPS correctamente reconocido por `is_ssl()`, también detrás de un proxy de confianza.
- El plugin `android/wordpress/uma-android-offline` de este repositorio, versión 1.0.7 o compatible con protocolo 2.
- El tema activo debe proporcionar la ruta `POST /mv-news/v1/publish`. Su implementación no forma parte de este repositorio Android/Windows. El puente delega en esa ruta y conserva sus permisos, cuotas, moderación y validaciones. Una dependencia ausente produce HTTP 503.
- El servidor debe transmitir la cabecera `Authorization` a PHP. No se envía el token en la URL.
- Excluir `/wp-json/uma-windows/v1/*` de cachés CDN/proxy. El plugin envía `private, no-store`, incluso en errores.

Copiar únicamente la carpeta `uma-windows-bridge` a `wp-content/plugins/` y activarla crea la tabla de avisos y una limpieza diaria. Activarla no publica anuncios ni modifica el tema. La desactivación retira la tarea programada y conserva datos. No se incluye un desinstalador que borre tokens, reservas o avisos silenciosamente.

`GET /wp-json/uma-windows/v1/status` permite comprobar versión, disponibilidad del plugin offline, publicador y tabla de avisos. También expone `max_file_bytes` (el límite actual de `wp_max_upload_size()`), `max_total_bytes` (104857600 bytes) y `max_files` (12). Se deben respetar simultáneamente los tres límites. El cliente puede mostrar estos límites al recuperar la conexión y conservar el trabajo si un adjunto los supera. Un proxy o servidor web puede imponer un límite menor que PHP/WordPress; ese límite externo no se puede descubrir con esta función. La comprobación es pública y no muestra datos de cuentas.

## Contrato de autenticación

Todas las rutas utilizan la base `/wp-json/uma-windows/v1` y JSON, excepto los archivos de publicación.

1. `POST /auth/start` con `{"device_name":"Mi ordenador"}` devuelve:

   ```json
   {
     "device_code": "secreto-opaco",
     "user_code": "ABCDE-12345",
     "verification_uri": "https://sitio/wp-admin/admin-post.php?action=uma_windows_authorize&user_code=ABCDE-12345",
     "expires_in": 600,
     "interval": 5
   }
   ```

2. Mostrar `user_code` en la aplicación y abrir `verification_uri` en el navegador del sistema. El usuario inicia sesión en WordPress si hace falta y compara el código. La aprobación requiere POST, un nonce de WordPress y confirmación expresa. El primer aprobador decide la identidad y una segunda cuenta no puede sustituirla.

3. `POST /auth/poll`, JSON `{"device_code":"secreto-opaco"}`, a intervalos de cinco segundos:

   - Pendiente: `{"status":"pending","interval":5}`.
   - Aprobado: `{"status":"approved","token":"uw1_…","expires_at":1799000000,"profile":{"id":7,"name":"…","slug":"…","email":"…","roles":["subscriber"]}}`.
   - Caducado/rechazado: `{"status":"expired","reason":"…"}`. `reason` puede faltar.
   - Consulta demasiado rápida: HTTP 429, `Retry-After: 5`, `{"status":"pending","error":"slow_down","interval":5}`. Volver a esperar; no reiniciar automáticamente la autorización.

El código del dispositivo contiene 256 bits aleatorios y solo se almacena su hash. El código visible de usuario es independiente. La autorización dura diez minutos. El token dura treinta días, se deriva de forma idempotente del secreto y una clave de WordPress, y solo se guarda su hash. Repetir la consulta después de una respuesta perdida devuelve el mismo token mientras la autorización siga vigente. Un token revocado no se reactiva mediante polling.

4. Para las rutas privadas enviar exclusivamente `Authorization: Bearer uw1_…`. El cliente no necesita cookies de WordPress ni `X-WP-Nonce`. Guardar el token con la protección de credenciales de Windows, fuera del renderer y de los registros.

5. `POST /auth/revoke` con bearer devuelve `{"revoked":true}`. La cuenta también puede revocar todas las conexiones desde su perfil estándar de WordPress (`/wp-admin/profile.php`). El cambio/restablecimiento de contraseña invalida tokens y autorizaciones pendientes mediante fingerprint y rotación de autorización. La instalación puede tener una página de perfil personalizada; verificar que no impida acceder al control de revocación.

El plugin no altera `determine_current_user` ni `rest_authentication_errors`. Sus permisos verifican el bearer. La identidad se aplica solo durante los callbacks privados y se restaura en `finally`, también al producirse una excepción. Los permisos del usuario se evalúan de nuevo en cada operación. Los límites por IP son un control básico con transients, no un sustituto de límites de tráfico del servidor.

## Cuenta y publicaciones

`GET /account` prefiere el endpoint `/uma-offline/v2/account` cuando está registrado en WordPress. Conserva su sobre de protocolo 2, `account_schema: 1`, propietario, fechas y estados de cada sección. Sólo usa `/uma-offline/v1/account` cuando V2 no está registrado. Una denegación 401/403, un error 404/500, un `WP_Error` o una respuesta incompleta de V2 se propagan sin probar V1. El cliente valida la forma y el propietario y conserva la última copia válida ante un error. La identidad de WordPress se restaura también si la delegación lanza una excepción.

El contrato V1 devuelve perfil y, según los tipos registrados, `listings`, `requests`, `bookings`, `moderation`. V2 ofrece estados por sección. Ambos contratos limitan la consulta a cuarenta elementos por sección y no representan necesariamente todo el historial.

`GET /submissions/<uuid-v4>` devuelve el recibo original de ese usuario:

- `unseen`: el servidor no conoce el envío.
- `processing`: reserva existente, resultado todavía no confirmado.
- `received`, `post_id`, `post_status`, `time`, y opcionalmente `featured_image`.
- `rejected`, `message`, `time`.

`POST /submissions/<uuid-v4>` recibe `multipart/form-data` con los campos de `android/app/src/main/assets/offline/form.json`. Los nombres son los originales: `title`, `content`, `category_id`, `subcategory_id`, `mv_price`, `mv_currency`, `mv_city`, `mv_phone`, `mv_accept_responsibility`, etc. Ver la lista cerrada `uma_windows_allowed_fields()`.

Los adjuntos utilizan `featured_image`, `gallery[]` y `videos[]`. El puente verifica la estructura de subida, su procedencia de una carga PHP, hasta doce archivos, el límite PHP/WordPress por archivo y un máximo agregado de 100 MiB. El tema vuelve a validar formato, permisos y campos según sus reglas. PHP y el servidor web pueden aplicar límites menores; deben configurarse explícitamente.

El cliente **no** envía contraseñas, cookies, ID de autor ni nonces. El servidor inyecta `uma_android_request`, `uma_android_nonce`, `mv_news_nonce`, `action` y el referente para la delegación. `uma_original_language` y `mv_social_form` pueden enviarse si el formulario vigente los necesita. Los permisos y nonces se generan para el usuario autenticado por bearer, nunca para una identidad elegida por el payload.

El puente registra un hash del contenido y de los bytes de archivos por `(usuario, UUID)`. Reutilizar el mismo UUID con otro contenido produce HTTP 409 `payload_conflict`. Además, el plugin original reserva el envío con `add_option`, evita su repetición y registra el ID real creado por WordPress. Una respuesta `received` procede del publicador existente: el puente no simula publicaciones.

### Reglas de recuperación

Consultar primero el recibo. Enviar solo si está `unseen`. Tras timeout conservar el UUID y consultar el recibo; `processing` **no autoriza a crear otro UUID ni a repetir automáticamente una publicación**. Una interrupción dentro del publicador puede dejar una reserva sin resolución; requiere revisión del servidor. Guardar el borrador para que no se pierda.

Un rechazo conserva el contenido. Si el usuario corrige el anuncio y decide volver a enviarlo, crear una operación nueva con nuevo UUID. Mantener inmutable la operación encolada y no interpretar una respuesta HTTP 200 como publicación si el recibo no confirma `received`.

## Avisos

`GET /notices?after=0&limit=50` devuelve:

```json
{
  "user_id": 7,
  "items": [
    {"id":"123","type":"listing_status","title":"Estado de tu anuncio","body":"…","url":"","post_id":55,"state":"pending","time":1796385600,"created_at":"2026-12-04T12:00:00Z","read":false}
  ],
  "next_cursor":"123",
  "has_more":false,
  "server_time":1796385600,
  "retention_days":180
}
```

`id` y `next_cursor` son cadenas decimales; `time`, `server_time` y `expires_at` son segundos Unix. La paginación es ascendente, admite hasta cien elementos y solo muestra eventos de la cuenta autenticada. Actualizar el cursor local después de guardar duraderamente los eventos. El historial empieza cuando se activa el plugin y se conserva 180 días; no recupera automáticamente avisos anteriores de Firebase.

`POST /notice-reads`, JSON `{"ids":["123"],"query":["121","122"]}`, marca `ids` y consulta cuáles de ambas listas están leídos. `query` es opcional. Devuelve `{"user_id":7,"read":["123"]}`. Cada lista admite hasta 160 IDs. El filtro por propietario impide leer o modificar avisos de otra cuenta.

Eventos incluidos:

- Transiciones reales del estado de anuncios/publicaciones del usuario (`transition_post_status`).
- Confirmación real de recepción de un envío Windows, deduplicada por UUID.

**No hay integración de pagos, FCM nativo de Windows ni avisos administrativos globales en esta versión.** No se ha identificado en el repositorio un hook de pago verificable. El cliente obtiene avisos mediante consulta autenticada mientras está en ejecución y los recupera al reconectar. La bandeja o el centro de notificaciones de Windows los gestiona el cliente. Cerrar completamente el proceso detiene este polling.

## Verificación

```sh
php -l windows/wordpress/uma-windows-bridge/uma-windows-bridge.php
php -l windows/wordpress/uma-windows-bridge/auth.php
php -l windows/wordpress/uma-windows-bridge/api.php
php -l windows/wordpress/uma-windows-bridge/notices.php
php windows/wordpress/tests/bridge-tests.php
```

El test aislado ejecuta el código del puente y el handler Android real contra un harness de WordPress y un publicador de prueba. Comprueba códigos, aprobación, privacidad de tokens, idempotencia, identidad, generación de nonces, rechazo delegado y revocación. No utiliza credenciales reales ni contacta un servidor. No acredita integración con el tema activo, subida multipart real, HTTPS/proxy, correo/OAuth, base de datos de avisos ni notificaciones de Windows.

La verificación histórica de 0.1.0 pasó 33 assertions aisladas mediante `@php-wasm/cli@3.1.67`. La versión 0.1.1 añade pruebas de preferencia V2, ausencia de degradación y restauración de identidad: la ejecución local mediante `@php-wasm/cli@3.1.67` pasó **43 assertions aisladas**. El job `wordpress-bridge` del workflow vuelve a ejecutarlas con PHP en Ubuntu; esta documentación no presupone que ese job haya terminado. Para reproducir la prueba cuando no exista PHP CLI instalado:

```sh
npm exec --yes --package=@php-wasm/cli@3.1.67 -- php-wasm-cli windows/wordpress/tests/bridge-tests.php
```

Antes de producción hacen falta una prueba en WordPress con una cuenta suscriptora de ensayo, una aprobación desde navegador, envío con fotografía al modo privado de ensayo del plugin original, interrupción/reintento, comprobación con otra cuenta y recuperación de avisos/lecturas. Conservar los recibos y los resultados de esas pruebas. No activar el modo de ensayo para cuentas de clientes.
