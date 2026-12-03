# Un Millón de Anuncios para Android

El paquete de Google Play es `com.unmillondeanuncios.app`. Con conexión, Android abre la misma página pública que el navegador móvil. WordPress suministra el diseño, las imágenes, los menús y el buscador. La cuenta, el acceso con Google y la publicación se abren en el navegador del sistema para utilizar su sesión. Firebase Cloud Messaging entrega los avisos del dispositivo.

## Compilar una actualización

Usa JDK 17, Android SDK 36 y el Gradle Wrapper incluido. En Firebase, descarga la configuración de la app Android con ese mismo identificador y guárdala como `app/google-services.json`. La copia local de las fuentes entregadas ya incluye esa configuración de cliente.

Incrementa `versionCode` y `versionName` en `app/build.gradle`. Para firmar una actualización del mismo paquete, facilita al proceso de compilación la ruta del almacén de la clave de subida en `UMA_UPLOAD_STORE` y su contraseña en `UMA_UPLOAD_PASSWORD`. El alias es `uma-upload`. La clave privada se conserva fuera del proyecto.

Desde esta carpeta en Windows ejecuta `.\gradlew.bat assembleRelease bundleRelease lintRelease`. Verifica la firma antes de distribuir. El APK queda en `app/build/outputs/apk/release` y el AAB en `app/build/outputs/bundle/release`.

## Qué se conserva sin conexión

La primera descarga necesita conexión. Para las páginas públicas admitidas, Android conserva una copia visual de la portada y de las páginas visitadas cuando terminan de cargar. Al perder la red muestra la copia disponible o el catálogo descargado. La barra superior permite acceder al catálogo sin conexión, con búsqueda, categorías, fichas, miniaturas y las diez últimas fichas públicas guardadas. Las copias visuales tienen límites de espacio y se leen con los scripts desactivados. El registro, el perfil, los favoritos de la cuenta y la publicación requieren conexión. Los avisos se activan con el permiso del usuario.

## Pruebas de dispositivo

Para probar Firebase en un teléfono de laboratorio, compila `assembleReleaseAndroidTest` con la misma firma del APK. El ejecutor estándar de Android descubre `PhysicalPushTest`. Usa un identificador aleatorio de un solo ensayo con el formato `uma-lab-` y 32 dígitos hexadecimales. Puedes pasarlo como argumento de instrumentación `umaTopic` o escribirlo antes de compilar en `app/build/private-test-assets/uma-lab-topic.txt`. Ese archivo solo se incluye en el APK de pruebas. El dispositivo debe tener servicios de Google Play y acceso al sitio.

Durante el ensayo, el emisor autorizado envía únicamente a los temas de ese ensayo terminados en `-fg` y `-bg`. El mensaje de datos debe llevar el título `Prueba de entrega UMA` y el campo `tag` igual al tema. El teléfono comprueba el registro en WordPress y consulta las notificaciones que Android mostró en primer y segundo plano. Al terminar se da de baja de los temas.

Para los ensayos locales de navegación, compila el APK de pruebas con `-PumaCatalogRunner`. El ejecutor `com.unmillondeanuncios.app.test/.CatalogChecks` admite las fases `mobile`, `catalog`, `connected`, `offline`, `reconnect` y `notices` mediante `am instrument -w -e phase`. Ejecuta primero la fase conectada, reinicia la app sin red para la fase sin conexión y restablece la red antes de probar la sincronización.
