# Un Millón de Anuncios para Android

El paquete de Google Play es `com.unmillondeanuncios.app`. WordPress suministra la vista móvil, el buscador, el perfil y el formulario de anuncios. Las páginas del dominio oficial se abren dentro de Android. Google, WhatsApp, correo y teléfono pueden abrir su propio servicio. Los avisos llegan mediante Firebase Cloud Messaging.

## Compilar una actualización

Usa JDK 17, Android SDK 36 y el Gradle Wrapper incluido. En Firebase, descarga la configuración de la app Android con ese mismo identificador y guárdala como `app/google-services.json`. El archivo de configuración de cliente se obtiene en la consola de Firebase.

Incrementa `versionCode` y `versionName` en `app/build.gradle`. Para firmar una actualización del mismo paquete, facilita al proceso de compilación la ruta del almacén de la clave de subida en `UMA_UPLOAD_STORE` y su contraseña en `UMA_UPLOAD_PASSWORD`. El alias es `uma-upload`. La clave privada se conserva fuera del proyecto.

Desde esta carpeta en Windows ejecuta `.\gradlew.bat assembleRelease bundleRelease lintRelease`. Verifica la firma antes de distribuir. El APK queda en `app/build/outputs/apk/release` y el AAB en `app/build/outputs/bundle/release`.

## Qué se conserva sin conexión

La distribución incluye la portada, la navegación original, los directorios y sectores, planes, empleo, transporte y otros documentos públicos. El generador `tools/prepare_offline.py` lee las páginas públicas y convierte imágenes a WebP. Requiere Python, lxml, Pillow, tinycss2 y rcssmin. Empaqueta un índice ligero y un documento por sección. Si una página temporalmente no responde, conserva la copia anterior e identifica su versión en el índice. El formulario incluido contiene las definiciones de los campos, sin datos de clientes.

Las secciones públicas se revalidan por idioma usando la revisión de WordPress y las cabeceras HTTP. Se reemplaza cada archivo después de completar y validar su descarga. Una tarea de Android comprueba el contenido cuando dispone de red. Las preferencias permiten limitar las descargas programadas a redes sin coste medido. El contenido de la web en línea sigue la versión publicada. Cambiar código nativo, permisos o el SDK requiere una nueva compilación firmada.

Una sesión verificada puede consultar su perfil y sus datos descargados en modo avión. Android Keystore protege los borradores, archivos adjuntos y la copia privada. Desde 1.2.7, una cookie que cambia o desaparece bloquea el acceso sin destruir los archivos cifrados. La verificación en WordPress de la misma cuenta permite recuperarlos; otra cuenta conserva un archivo independiente. Cerrar sesión bloquea también las respuestas anteriores y exige una nueva sesión verificada. El borrador se envía únicamente después de elegir «Enviar a revisión». Android valida la sesión y consulta el recibo asociado al identificador del borrador. El formulario original de WordPress aplica los límites y permisos. Las opciones que requieren contratación se revisan en línea.

El complemento `wordpress/uma-android-offline` proporciona la revisión del contenido y los recibos por usuario. Su desactivación conserva los borradores en los teléfonos. El ensayo aislado del servidor se ejecuta con `php tools/test-submissions.php`. En Herramientas → Sincronización Android se puede cambiar un marcador de prueba y contrastar su valor con Almacenamiento y funcionamiento offline en el dispositivo. Los estilos y las imágenes incluidos en la instalación inicial se renuevan al volver a generar los recursos de la APK.

## Pruebas de dispositivo

La 1.2.4 muestra primero la bienvenida local y abre directamente el enlace recibido. En la primera instalación se puede omitir la introducción. Para volver a consultarla, abre la ayuda en Almacenamiento. Mientras la app permanece en primer plano comprueba la revisión a los doce segundos y después cada cinco minutos. Android también conserva la tarea periódica en segundo plano, sujeta a las restricciones del dispositivo.

Compila `assembleReleaseAndroidTest` con la firma del APK. El ejecutor predeterminado usa `Release125Test` para medir la portada y comprobar un arranque sin red seguido de recuperación. `Release124Test` se puede seleccionar para abrir Contacto mediante el resolvedor de Android y esperar la descarga automática de una revisión pública de WordPress. Para ensayar la actualización utiliza una instalación limpia o cambia el marcador de prueba en WordPress antes de abrir una instalación sincronizada. La prueba compara el identificador publicado, el marcador y la portada guardada. Usa una sesión de prueba distinta para las verificaciones de perfiles y cuentas.

El ensayo de modo avión usa la clase `com.unmillondeanuncios.app.OfflineRevisionDeviceTest`. Primero descarga la revisión por el flujo normal y luego abre Almacenamiento sin conexión, comprueba el marcador y recorre las ocho secciones y los idiomas. Para seleccionarlo en la consola web de Test Lab, crea un archivo vacío llamado `app/build/private-test-assets/uma-lab-offline-revision.flag` antes de compilar únicamente el APK de pruebas. Retira el archivo al terminar.

Para probar notificaciones, selecciona explícitamente la clase `com.unmillondeanuncios.app.PhysicalPushTest`. Usa un identificador aleatorio de un solo ensayo con el formato `uma-lab-` y 32 dígitos hexadecimales. Puedes pasarlo como argumento de instrumentación `umaTopic` o escribirlo antes de compilar en `app/build/private-test-assets/uma-lab-topic.txt`. Ese archivo solo se incluye en el APK de pruebas. El dispositivo debe tener servicios de Google Play y acceso al sitio.

Durante el ensayo, el emisor autorizado envía únicamente a los temas de ese ensayo terminados en `-fg` y `-bg`. El mensaje de datos debe llevar el título `Prueba de entrega UMA` y el campo `tag` igual al tema. El teléfono comprueba el registro en WordPress y consulta las notificaciones que Android mostró en primer y segundo plano. Al terminar se da de baja de los temas.

Para los ensayos locales de navegación, compila el APK de pruebas con `-PumaCatalogRunner`. El ejecutor `com.unmillondeanuncios.app.test/.CatalogChecks` admite las fases `mobile`, `catalog`, `connected`, `offline`, `reconnect` y `notices` mediante `am instrument -w -e phase`. Ejecuta primero la fase conectada, reinicia la app sin red para la fase sin conexión y restablece la red antes de probar la sincronización.

## Versión 1.2.6 (13)

Si el arranque tarda más de quince segundos, se presenta la copia guardada y se conserva la petición original. La aplicación puede mostrar la web cuando termine de prepararse, mientras el usuario no haya empezado a utilizar la copia local. Cualquier toque cancela ese cambio automático. Un fallo permite como máximo dos reintentos. La comprobación visual del arranque tiene un límite de sesenta segundos y no desplaza una página normal donde el usuario ya esté trabajando.

La bienvenida espera al documento preparado y a la confirmación visual del WebView. En el portal local se espera a la hoja de estilos y a la decodificación de las imágenes visibles, con una espera limitada para que un recurso defectuoso no bloquee la aplicación. Una nueva hoja se carga antes de sustituir la que se está mostrando.

Después de completar una revisión, el portal actualiza la sección pública visible conservando la ruta y la posición. Aplaza ese cambio cuando hay un menú abierto o un campo en uso. No reconstruye los borradores durante la sincronización. El descargador prepara el CSS y solo publica su asociación después de guardar correctamente el HTML; una revisión con recursos incompletos no se anuncia como terminada.

Los recursos iniciales de WordPress incluidos en esta versión conservan la revisión 23.51.44 y las excepciones de origen declaradas en `bundle.json`. Esta actualización no incorpora diseños de un tema que todavía no esté desplegado. La cabecera y navegación empaquetadas necesitan regenerarse y compilarse cuando se apruebe una nueva base visual. Algunos textos de diálogos nativos siguen pendientes de traducción.

Las pruebas locales y sus límites se describen en `tools/tests/README.md`. Esas pruebas no sustituyen la compilación Android, la revisión visual en un teléfono, la comprobación de firma ni las pruebas instrumentadas.

## Versión 1.2.7 (14)

Esta revisión conserva las correcciones de arranque y navegación de 1.2.6. Asocia la copia privada a la identidad confirmada por `users/me`, conserva los alias y adjuntos cifrados de la instalación anterior y bloquea la vista mientras una cookie nueva necesita verificarse. Una respuesta atrasada, un editor de otra cuenta o una sesión rechazada no pueden guardar datos en la cuenta que se acaba de abrir.

El formulario guarda al escribir y al cambiar cada campo. Ocultar el portal o pausar la actividad solicita además un último guardado. Si el almacenamiento falla, se informa al usuario y se evita abandonar el editor por navegación interna. Android no garantiza que un callback JavaScript pendiente termine si el proceso se cierra de forma abrupta; el guardado durante la escritura reduce esa ventana.

El registro de Firebase usa el protocolo 54 del tema WordPress/PWA 23.51.54: identificador y secreto aleatorios por instalación, cookie y nonce para asociar la cuenta, y secuencia de operaciones para rechazar respuestas y peticiones atrasadas. La confirmación debe incluir la instalación, cuenta, asociación y caducidad esperadas. La app renueva el registro al cambiar la sesión, token o idioma, y después del intervalo de seis horas cuando se ejecuta una comprobación. El sistema operativo decide cuándo concede trabajo en segundo plano; no se promete una ejecución exacta cada seis horas.

Los avisos privados se comprueban contra el destinatario actual antes de guardarse y de mostrarse. Cerrar sesión bloquea esos avisos en el dispositivo y deja pendiente la desvinculación del servidor cuando no hay conexión. Desactivar notificaciones deja pendiente la baja y la eliminación del token hasta que puedan completarse. La revocación puede reintentarse al abrir o reanudar la app y en la tarea periódica con red. El backend manda avisos privados genéricos y abre la bandeja del sitio; no incluye su contenido privado en la pantalla de bloqueo.

Esta versión necesita el servidor del protocolo 54 para confirmar las nuevas asociaciones. Un servidor anterior no se considera una confirmación válida y no habilita avisos privados mediante un simple ID enviado por el cliente. No cambia el complemento Android de recibos ni los recursos públicos empaquetados. La cobertura offline completa, la recuperación de todos los avisos perdidos, la bandeja común y el plan completo de reintentos siguen en las siguientes etapas.

La revisión de código y las pruebas locales no producen un APK/AAB firmado. Para distribuir se necesita el SDK, la configuración legítima de Firebase, la clave de subida y la ejecución de las pruebas instrumentadas. Las clases nuevas `AccountIdentityDeviceTest` y `LogoutNavigationDeviceTest` validan Keystore, cuentas y el enlace de cierre de sesión en Android; los ensayos locales de política no sustituyen esas comprobaciones.
