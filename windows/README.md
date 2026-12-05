# Un Millón de Anuncios para Windows

**Versión 0.3.0 · 5 de diciembre de 2026**

Aplicación de escritorio destinada a Windows 11 x64. Incluye la interfaz, las páginas públicas y un catálogo inicial de **37 anuncios en español con sus 37 fotografías**, disponibles desde la primera apertura sin internet. Conserva borradores y archivos en el ordenador y, cuando hay conexión, actualiza el contenido y tramita los envíos que el usuario haya autorizado.

La entrega 0.3.0 añade la edición portable y el empaquetado MSIX para preparar Microsoft Store. Cada canal utiliza su configuración de actualizaciones y almacenamiento. La instalación NSIS conserva su perfil anterior; la edición portable y la edición MSIX utilizan perfiles propios. No se importan automáticamente claves ni borradores entre canales.

La aceptación de esta compilación se registra en [ACCEPTANCE-0.3.0.md](docs/ACCEPTANCE-0.3.0.md). La evidencia histórica de la versión anterior permanece en [ACCEPTANCE-0.2.0.md](docs/ACCEPTANCE-0.2.0.md).

## Instalador, portable y Microsoft Store

| Edición | Uso | Actualización y datos |
| --- | --- | --- |
| EXE con instalador | Instalar o actualizar la aplicación en Windows x64. | Conserva el perfil de la instalación anterior. Actualización manual mientras falten la firma y el canal de distribución. |
| EXE portable | Abrir sin ejecutar un asistente de instalación. | Se actualiza sustituyendo el ejecutable. Los datos quedan en el perfil de ese usuario de Windows, protegidos con DPAPI; no son un perfil transportable entre ordenadores. |
| MSIX de prueba | Comprobar el empaquetado y la activación con identidad Windows. | Usa una identidad de pruebas. No es un paquete aprobado ni publicable en Microsoft Store. |
| MSIX con identidad de Store | Generar el candidato de envío con los valores exactos de Partner Center. | Las actualizaciones corresponden a Store. Requiere completar la identidad, aceptación y certificación. |

Para el cliente 0.3.0, la versión del paquete MSIX es **1.3.0.0**. La versión del paquete usa cuatro componentes y se mantiene separada de la versión de la aplicación.

El generador de producción se detiene si faltan los datos de Partner Center; no rellena el editor con valores ficticios. La ficha en español, la ficha en inglés y las notas de presentación están en [store/](store/). En ambos canales MSIX se bloquea el actualizador NSIS. El inicio automático no se ofrece en MSIX ni portable mientras no exista la integración de inicio correspondiente.


## Qué permite hacer sin conexión

| Situación | Funciones disponibles |
| --- | --- |
| Primera apertura, sin descargar datos de una cuenta | Consultar y buscar entre los 37 anuncios incluidos, abrir sus fotografías y las páginas públicas, cambiar ajustes y crear borradores de invitado con archivos adjuntos. |
| Después de una sincronización | Consultar el catálogo descargado, buscar y filtrar dentro de él, abrir contenidos guardados, consultar favoritos locales y revisar avisos ya recibidos. |
| Trabajo pendiente de envío | Guardar los campos y archivos de un anuncio y conservar el trabajo entre aperturas. |
| Reconexión con una cuenta autorizada | Consultar recibos y avisos, tramitar únicamente los anuncios marcados para envío y después actualizar el contenido público. |

La primera autenticación, la publicación efectiva, la moderación y la recepción de información nueva requieren conexión y los servicios de WordPress. Un borrador guardado no equivale a un anuncio publicado. La aplicación conserva el identificador y el estado confirmado por el servidor.

Los recursos incluidos son una **copia pública fechada** del tema 23.51.49: 22 páginas, 345 hojas CSS independientes y 126 imágenes en total, entre ellas las 37 fotografías del catálogo inicial. La interfaz identifica el contenido incluido y su antigüedad. Los precios, las estadísticas y la disponibilidad corresponden a esa copia hasta que se actualizan desde el servidor.

El catálogo inicial se incorpora cuando falta contenido de ese idioma; una apertura posterior conserva el catálogo ya descargado, incluso si el servidor devolvió una lista vacía. Cuando todavía no hay un catálogo del idioma seleccionado, se utiliza el español incluido y se identifica el idioma mostrado. La búsqueda funciona sobre el contenido local y conserva el texto, el foco y la selección mientras llegan actualizaciones.

## Uso inicial

1. Abre la aplicación y, si procede, elige el idioma. En **Anuncios guardados** puedes buscar desde el primer inicio sin conexión.
2. En **Publicar**, prepara un borrador. El guardado automático conserva los campos mientras trabajas. Los archivos seleccionados se copian al almacenamiento de la aplicación.
3. Para enviar, abre **Mi cuenta** e inicia la conexión con WordPress. Se abrirá el navegador habitual: inicia sesión, compara el código mostrado y aprueba la conexión del ordenador.
4. Si el borrador se creó como invitado, utiliza la acción de asociarlo a tu cuenta. Esta asignación requiere una elección explícita.
5. Completa los campos obligatorios, añade una imagen principal y elige **Enviar a revisión al conectar**. La cola distingue entre guardado, pendiente, enviando, recibido y error.
6. **Retirar de la cola** permite volver a editar un anuncio pendiente o que requiere autenticación, siempre que todavía no haya comenzado ningún intento de envío. Una operación que ya pudo llegar al servidor conserva su UUID y espera confirmación.
7. Usa **Sincronizar ahora** para solicitar una comprobación inmediata. Con la aplicación ejecutándose también se realizan comprobaciones periódicas.

### Cuenta, renovación y estado del puente

Cuando una sesión caduca, la cuenta conserva sus borradores y archivos y muestra **Renovar conexión**. La renovación vuelve a solicitar autorización en el navegador; no exige cerrar sesión ni descartar el trabajo guardado. La caducidad también se refleja cuando el ordenador está sin conexión. La interfaz distingue una solicitud de autorización pendiente, completada, caducada o fallida.

La disponibilidad del puente tiene tres estados: confirmada, no disponible y todavía no confirmada. La ausencia de conexión no se presenta por sí sola como prueba de que el complemento falte. Los borradores locales permanecen disponibles en cualquiera de esos estados.

Los adjuntos admiten hasta 12 archivos, 64 MiB por archivo y 100 MiB en conjunto. WordPress o su servidor pueden imponer límites menores, que se comprueban cuando están disponibles y durante el envío.

## Sincronización y contenido descargado

Después de comprobar la conexión, la sincronización atiende primero la cuenta, los envíos pendientes, sus recibos y los avisos. Las páginas, el catálogo público y las imágenes se descargan después, con tiempos y cantidades limitados para que una imagen lenta no retrase la confirmación de un envío.

Las imágenes descargadas se reutilizan durante 24 horas antes de intentar renovarlas. Si una renovación falla, se conserva la copia anterior cuando sigue disponible. La limpieza automática retira imágenes de caché que ya no están referenciadas y mantiene las utilizadas por otros idiomas o páginas.

En **Ajustes → Liberar contenido descargado**, la aplicación cancela y espera la sincronización activa antes de limpiar la caché. Retira las referencias a imágenes eliminadas y las páginas descargadas que podrían apuntar a ellas; la navegación puede volver a las páginas incluidas. Los anuncios conservan sus campos y la interfaz ofrece una imagen de sustitución cuando no hay una fotografía disponible. Los borradores, sus archivos y la cola de envío se conservan.

## Datos locales y privacidad

La carpeta de datos se crea dentro del perfil de usuario que devuelve Electron mediante `app.getPath('userData')`, en su subcarpeta `data`.

- SQLite conserva ajustes, catálogo, cuentas, borradores, cola, favoritos y avisos.
- Los perfiles, borradores, favoritos, avisos privados, tokens y archivos adjuntos usan cifrado AES-256-GCM.
- La clave de contenido se protege con el almacén seguro de Windows mediante Electron `safeStorage` y DPAPI. Esta protección se aplica también a los borradores de invitado.
- El catálogo y las copias públicas se almacenan como contenido público local.
- Cada operación pendiente permanece vinculada a su cuenta. Cambiar de cuenta no envía operaciones de la anterior.
- Cerrar sesión retira la sesión activa y conserva los borradores protegidos.

La protección de la clave pertenece al perfil de Windows. Copiar la carpeta de datos a otro ordenador no constituye por sí solo un procedimiento de recuperación compatible. La desinstalación está configurada para conservar los datos de la aplicación.

El ensayo Linux usa una clave aleatoria de prueba y no acredita DPAPI. La aceptación nativa en Windows Server 2025 comprobó la recuperación de datos cifrados entre procesos independientes y la conservación del perfil después de instalar 0.2.0 sobre el ejecutable auténtico 0.1.0, utilizando DPAPI real. El reinicio completo de Windows y la recuperación en un equipo Windows 11 siguen en la lista de aceptación manual.

## Conectar el sitio de WordPress

El componente del servidor sigue siendo **UMA Windows Bridge 0.1.0**, ubicado en `wordpress/uma-windows-bridge`. Esta versión 0.2.0 del cliente no modifica el backend. El puente se instaló y activó en el sitio de destino el 4 de diciembre de 2026; la comprobación registrada de `GET /wp-json/uma-windows/v1/status` respondió HTTP 200 con versión 0.1.0, autorización `device-authorization`, protocolo de envíos 2 y complemento offline, publicador y tabla de avisos disponibles.

El servidor declaró un máximo de 2147483648 bytes por archivo, 104857600 bytes en conjunto y 12 archivos. La aplicación mantiene su límite propio de 64 MiB por archivo y 100 MiB en conjunto. Quedan pendientes la autorización de una cuenta real, el envío integrado desde el ejecutable y la recuperación de avisos de esa cuenta.

Para funcionar requiere:

- WordPress 6.0 o posterior, PHP 7.4 o posterior y HTTPS.
- El complemento `uma-android-offline` 1.0.7, o una versión compatible con su protocolo 2.
- La ruta `POST /wp-json/mv-news/v1/publish`, proporcionada por el tema activo.
- Paso de la cabecera `Authorization` a PHP y exclusión de `/wp-json/uma-windows/v1/*` de la caché del servidor o CDN.

La versión de Windows reutiliza las reglas actuales de anuncios, planes, permisos y moderación de ese publicador. El tema completo que implementa la publicación no está incluido en este repositorio.

### Instalación del complemento ZIP

El sitio de destino ya tiene la versión 0.1.0 del puente activa. Para desplegarla en otro entorno:

1. Obtén `UMA-Windows-Bridge-0.1.0.zip` del artefacto de compilación o prepáralo desde `windows` en PowerShell:

   ```powershell
   Compress-Archive -Path wordpress/uma-windows-bridge -DestinationPath UMA-Windows-Bridge-0.1.0.zip
   ```

2. En WordPress, abre **Plugins → Añadir nuevo → Subir plugin**, selecciona ese ZIP, instálalo y actívalo. El ZIP debe contener la carpeta `uma-windows-bridge` en su raíz.
3. Comprueba [el estado del puente](https://unmillondeanuncios.online/wp-json/uma-windows/v1/status). Debe indicar versión 0.1.0 y los servicios requeridos disponibles.
4. Completa una prueba con una cuenta de ensayo: autorización desde el navegador, envío de un borrador con imagen, consulta del recibo y recuperación de avisos.

El complemento solicita una aprobación expresa en el navegador y entrega un token limitado a la cuenta autorizada. El token permanece en el proceso principal y el almacenamiento protegido del ordenador. Para contratos, límites y revocación de conexiones, consulta [la documentación del puente](wordpress/README.md).

## Notificaciones y ejecución en segundo plano

La aplicación conserva su historial de avisos e implementa notificaciones nativas de Windows. **Su visualización real sigue pendiente de comprobación.** El puente dispone de su tabla de avisos y está preparado para suministrar cambios del estado de las publicaciones del usuario y confirmaciones de recepción de sus envíos. La recuperación integrada de estos eventos con una cuenta real también sigue pendiente.

La recepción remota se realiza mediante consultas autenticadas periódicas mientras la aplicación está ejecutándose. La comprobación se programa cada 60 segundos; una sincronización en curso o una conexión lenta pueden demorarla. **Mantener en la bandeja al cerrar la ventana** deja el proceso ejecutándose. **Salir** termina el proceso y detiene las consultas.

Los avisos pendientes se recuperan al volver a abrir la aplicación y conectarse. No se implementa FCM nativo para Windows, recepción con el programa completamente cerrado, recepción con el ordenador apagado, avisos de pagos ni avisos administrativos globales. El historial del puente comienza al activar el complemento y se conserva en el servidor durante 180 días.

## Arquitectura y diseño

| Componente | Implementación |
| --- | --- |
| Aplicación de escritorio | Electron 45.6.1 con su entorno Node incluido. |
| Persistencia | SQLite integrado en Node, WAL, esquema versionado y consultas parametrizadas. |
| Interfaz | HTML, CSS y JavaScript locales; esquema `uma://app`; contenido saneado con DOMPurify. |
| Aislamiento | Renderer sin Node, contexto aislado, sandbox y comunicación limitada al proceso principal. |
| Recursos visuales | Tema 23.51.49, cabecera original completa, 22 páginas, 126 imágenes y 345 hojas CSS independientes. |
| Catálogo inicial | 37 anuncios en español y 37 fotografías locales; fecha y procedencia identificadas en la interfaz. |
| Conexión | HTTPS al dominio oficial desde el proceso principal, autorización en navegador y cola persistente. |
| Instalador | electron-builder 26.18.0, NSIS completo para Windows x64. |

Las hojas CSS se mantienen separadas para conservar el orden de los bloques de estilo de la web. `scripts/prepare-assets.cjs` incorpora las rutas de `bundle.cssFiles` antes de los ajustes específicos de escritorio.

Hay textos de interfaz en español, francés, inglés, portugués, chino y árabe, con dirección RTL para árabe. La copia pública inicial está en español y se identifica su idioma cuando se muestra como alternativa. La revisión completa de las traducciones de todas las páginas sigue pendiente.

## Referencia verificada de la versión anterior 0.2.0

| Comprobación | Estado registrado |
| --- | --- |
| Pruebas JavaScript | 54 aprobadas en Linux y Windows. |
| Compilación TypeScript | Aprobada localmente. |
| Electron en Linux | Arranque offline, búsqueda local y actualización del catálogo conservando consulta, foco y selección aprobados. |
| Compilación e instalación Windows 0.2.0 | Aprobadas en Windows Server 2025 Datacenter. |
| Actualización instalada desde 0.1.0 | Aprobada: perfil completo conservado, borrador y favorito recuperados. |
| Dos procesos Windows con el mismo perfil y DPAPI | Aprobados: borrador, cola, adjunto, ajustes, favoritos, catálogo y aviso leído. |
| Windows 11 limpio, red físicamente desconectada y reinicio del sistema | Pendiente de aceptación manual. |
| Cuenta real, publicación y avisos integrados | Pendiente. |
| Entrega visual de notificaciones, firma y actualización automática | Pendiente. |

El instalador verificado es `UMA-Windows-Setup-x64-0.2.0.exe`: **132784496 bytes (132.78 MB)**. Su SHA-256 es `0716e8c4b1ee138d28a67a9207498621662fe6c0bbaadbf77a904f6addd432f5`. El artefacto de CI es `UMA-Windows-0.2.0-x64`, identificador `15841360888`. El código probado corresponde a `7ddbfa0908ed912aebf805f9e46478796a41e578`. El paquete del backend conserva su nombre `UMA-Windows-Bridge-0.1.0.zip`.

La referencia histórica del instalador anterior y sus hashes está en [CHANGELOG.md](CHANGELOG.md). Los resultados más recientes, la ejecución correspondiente y sus límites se registran en [ACCEPTANCE-0.2.0.md](docs/ACCEPTANCE-0.2.0.md).

## Compilar y verificar

Para desarrollar o compilar se necesitan **Windows, Node.js 24, npm y Python con Pillow**. Estas herramientas se utilizan en el equipo de desarrollo; el instalador completo está diseñado para incluir el entorno necesario en el equipo del usuario.

Desde la raíz del repositorio, en PowerShell:

```powershell
cd windows
python -m pip install Pillow==12.0.0
npm ci --no-audit --no-fund
npm run dist:win
npm run test:smoke
```

`npm run dist:win` compila, ejecuta las pruebas y genera el instalador sin publicarlo. Para ejecutar sólo las pruebas de desarrollo, usa `npm test`. El instalador generado se encuentra en:

```text
release/UMA-Windows-Setup-x64-0.2.0.exe
```

`npm run test:smoke` abre Electron con un perfil temporal y un cliente configurado como desconectado. Comprueba la interfaz, la búsqueda del catálogo, la actualización conservando el foco y la reapertura del almacenamiento dentro del proceso. Guarda JSON, registros y capturas en `test-results`.

Para comprobar dos procesos independientes en Windows:

```powershell
$env:UMA_SMOKE_EXE = 'C:\ruta\instalada\UnMillonDeAnuncios.exe'
$env:UMA_EXPECTED_VERSION = '0.2.0'
$env:UMA_TEST_OUTPUT = Join-Path $PWD 'test-results/restart'
node scripts/electron-smoke.cjs --restart
```

Este ensayo prepara un perfil sintético nuevo, ejecuta `seed`, espera su salida y ejecuta `verify` con el mismo perfil. Comprueba borrador, cola, adjunto cifrado, favoritos, ajustes, catálogo y aviso leído. El primer proceso guarda los datos; el segundo los verifica sin volver a crearlos. Las fases persistentes requieren Windows con su protección real de claves.

El workflow [UMA Windows Offline](../.github/workflows/windows-offline.yml) comprueba desarrollo y aplicación empaquetada, descarga el artefacto auténtico 0.1.0 mediante autenticación y exige sus hashes fijados. Después instala 0.1.0, obtiene un borrador cifrado de su propio proceso, instala 0.2.0 sobre la misma ruta y verifica que conserva esos datos. Finalmente ejecuta el ensayo de dos procesos con el EXE 0.2.0 instalado.

La prueba de actualización guarda un borrador y un favorito mediante la API local del binario 0.1.0 original en modo normal. Conserva el perfil completo, espera la escritura de su protección y solicita un cierre ordenado. No abre un puerto TCP ni modifica el ejecutable anterior. La persistencia de adjuntos y cola se cubre por separado entre procesos 0.2.0. El informe conjunto queda en `test-results/upgrade/acceptance-result.json`, junto con los resultados individuales. El ejecutor de instalación se reserva a runners efímeros de GitHub Actions y se detiene si encuentra un perfil de datos previo.

El artefacto incluye instalador, ZIP del puente, hashes y evidencia, con conservación de 14 días. La descarga del artefacto anterior también depende de su disponibilidad; si falta o su hash no coincide, la aceptación se detiene.

Para abrir el proyecto durante el desarrollo, usa `npm start`. `npm run pack:win` prepara la carpeta de aplicación. `npm run dist:portable` genera la edición sin asistente. Su aceptación específica figura en el registro de 0.3.0.

### Actualizar la copia pública incluida

Los recursos actuales ya están incluidos. Para regenerar deliberadamente la captura de páginas y recursos:

```powershell
python -m pip install lxml Pillow
python scripts/refresh-snapshot.py
python scripts/refresh-catalog.py
npm run build
```

El capturador utiliza páginas públicas sin cookies ni credenciales, conserva los recursos locales y registra versión y fecha. `scripts/refresh-catalog.py` descarga el catálogo público completo sin credenciales, comprueba su paginación e incluye las fotografías antes de reemplazar `resources/snapshot/catalog.json`. Debe ejecutarse después de renovar las páginas para restaurar las referencias de las fotos del catálogo en el manifiesto. Esta operación afecta a los recursos de Windows.

## Generar el paquete para Microsoft Store

En Windows con Node.js 24, Python/Pillow y el SDK de Windows:

```powershell
npm ci
npm test
npm run dist:msix:qa
```

La ruta anterior produce un paquete con identidad de prueba claramente identificada. Para el candidato de Store, copia `store/store-identity.example.json` a `store/store-identity.json`, introduce la identidad exacta de Partner Center y ejecuta:

```powershell
npm run dist:msix:store
```

No incluyas contraseñas, claves privadas ni credenciales en ese JSON. Los valores son los identificadores públicos del producto. El workflow declara una entrada manual `store_identity_json` para ese JSON; su disponibilidad manual requiere que GitHub tenga el workflow en la rama predeterminada. Crear el paquete no inicia un envío a Microsoft.

Microsoft firma los MSIX tras la certificación de Store. Un certificado temporal utilizado por el ensayo del runner sirve únicamente para esa prueba. La comprobación con MakeAppx y el arranque instalado no equivalen al Windows App Certification Kit ni a la aprobación de la tienda. Consulta las [notas de presentación](store/SUBMISSION-NOTES.md).

## Actualizaciones y límites

El canal automático queda inactivo mientras falten una dirección de distribución y el editor de firma en `update-policy.json`, además de los paquetes y la configuración de firma correspondientes. El nombre del editor debe coincidir con el certificado de producción. La firma digital y una actualización firmada de extremo a extremo están pendientes.

La actualización manual desde 0.1.0 tiene ahora un ensayo nativo preparado, cuyo resultado debe registrarse después de ejecutarlo. No equivale a una actualización automática firmada ni a un reinicio completo del sistema operativo.

Si el servidor responde `processing`, la aplicación conserva el mismo UUID y consulta su recibo. Una interrupción dentro del publicador puede dejar ese estado sin resolver y requiere revisión del servidor. El cliente mantiene la operación para su confirmación.

Los favoritos siguen siendo locales. La sincronización con la cuenta web, los pagos, las traducciones completas, la distribución en una tienda y las verificaciones enumeradas en [ACCEPTANCE-0.2.0.md](docs/ACCEPTANCE-0.2.0.md) permanecen pendientes.
