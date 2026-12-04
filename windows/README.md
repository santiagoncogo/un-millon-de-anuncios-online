# Un Millón de Anuncios para Windows

**Versión 0.1.0 · primera versión · 4 de diciembre de 2026**

Aplicación de escritorio destinada a Windows 11 x64 que abre una interfaz incluida en el equipo, conserva borradores y permite consultar contenido guardado sin internet. Cuando dispone de conexión, actualiza el catálogo y puede enviar las operaciones que el usuario haya autorizado.

**El instalador x64 está generado y verificado.** La compilación automática aprobó 35 pruebas y tres ensayos reales de Electron —desarrollo, aplicación empaquetada y aplicación instalada— en Windows Server 2025 Datacenter 10.0.26100. La instalación NSIS terminó correctamente y la aplicación instalada abrió su contenido offline, reabrió SQLite y recuperó su clave mediante DPAPI real. El modo de ensayo simula la desconexión; sigue pendiente una instalación en Windows 11 limpio con la red físicamente desconectada. El complemento de conexión con WordPress está instalado y activo; quedan pendientes la autorización de una cuenta real y la publicación integrada desde el ejecutable. Esta versión no tiene firma digital ni está publicada en una tienda. Los resultados y sus límites están en [ACCEPTANCE.md](docs/ACCEPTANCE.md).

## Qué permite hacer sin conexión

| Situación | Funciones disponibles |
| --- | --- |
| Primera apertura, sin descargar datos de una cuenta | Mostrar la interfaz y las páginas públicas incluidas; consultar categorías; cambiar ajustes; crear borradores de invitado y añadir fotografías o vídeos. |
| Después de una sincronización | Consultar el catálogo descargado, buscar y filtrar dentro de él, abrir los contenidos guardados, consultar favoritos locales y revisar los avisos ya recibidos. |
| Trabajo pendiente de envío | Guardar los campos y archivos de un anuncio, cerrar y volver a abrir la aplicación conservando el trabajo. |
| Reconexión con una cuenta autorizada | Consultar cambios del servidor y tramitar únicamente los anuncios marcados expresamente para envío. |

La primera autenticación, la publicación efectiva, la moderación y la recepción de información nueva requieren conexión y los servicios de WordPress. Un borrador guardado no equivale a un anuncio publicado. La aplicación conserva el identificador y el estado real confirmado por el servidor.

Los documentos incluidos son una **copia pública fechada** del tema 23.51.49: 22 páginas y 93 imágenes referenciadas. La interfaz muestra la antigüedad de esa copia. Las estadísticas y ofertas incluidas no deben interpretarse como información actual hasta que se actualicen desde el servidor. El buscador local trabaja sobre el catálogo descargado.

## Uso inicial

1. Abre la aplicación y, si procede, elige el idioma.
2. En **Publicar**, prepara un borrador. El guardado automático conserva los campos mientras trabajas. Los archivos seleccionados se copian al almacenamiento de la aplicación.
3. Para enviar, abre **Cuenta** e inicia la conexión con WordPress. Se abrirá el navegador habitual: inicia sesión, compara el código mostrado y aprueba la conexión del ordenador.
4. Si el borrador se creó como invitado, utiliza la acción de asociarlo a tu cuenta. Esta asignación requiere una elección explícita.
5. Completa los campos obligatorios, añade una imagen principal y elige enviar a revisión. La cola distingue entre guardado, pendiente, enviando, recibido y error.
6. Usa **Sincronizar ahora** para solicitar una comprobación inmediata. Con la aplicación ejecutándose también se realizan comprobaciones periódicas.

Si UMA Windows Bridge no está disponible, se muestra esa condición y los borradores locales siguen disponibles. La caducidad de una sesión conserva el trabajo; para enviarlo será necesario iniciar sesión de nuevo.

Los adjuntos admiten hasta 12 archivos, 64 MiB por archivo y 100 MiB en conjunto. WordPress o su servidor pueden imponer límites menores, que se comprueban cuando están disponibles y durante el envío.

## Datos locales y privacidad

La carpeta de datos se crea dentro del perfil de usuario que devuelve Electron mediante `app.getPath('userData')`, en su subcarpeta `data`.

- SQLite conserva ajustes, catálogo, cuentas, borradores, cola, favoritos y avisos.
- Los perfiles, borradores, favoritos, avisos privados, tokens y archivos adjuntos usan cifrado AES-256-GCM.
- La clave de contenido se protege con el almacén seguro de Windows mediante Electron `safeStorage` y DPAPI. Esta protección se aplica también a los borradores de invitado.
- El catálogo y las copias públicas no contienen credenciales y se almacenan como contenido público local.
- Cada operación pendiente permanece vinculada a su cuenta. Cambiar de cuenta no envía operaciones de la anterior.
- Cerrar sesión retira la sesión activa y conserva los borradores protegidos. Limpiar imágenes descargadas no elimina adjuntos de borradores.

La protección de la clave pertenece al perfil de Windows. Copiar la carpeta de datos a otro ordenador no constituye por sí solo un procedimiento de recuperación compatible. La desinstalación está configurada para conservar los datos de la aplicación; no elimina silenciosamente los borradores.

Los ensayos de Windows usaron datos temporales y la protección real del perfil de Windows: los tres registraron `keyProtection: "windows-dpapi"` y `protectedKeyReopened: true`. En Linux se utiliza una clave de prueba aleatoria; ese resultado no acredita DPAPI. La reapertura comprobada no incluye un reinicio completo del sistema operativo.

## Conectar el sitio de WordPress

El componente del servidor es **UMA Windows Bridge 0.1.0**, ubicado en `wordpress/uma-windows-bridge`. Es independiente del ejecutable y **está instalado y activo en el sitio de destino**. El 4 de diciembre de 2026, WordPress confirmó su activación y `GET /wp-json/uma-windows/v1/status` respondió HTTP 200 con versión 0.1.0, autorización `device-authorization`, protocolo de envíos 2 y `offline_plugin_available`, `publisher_available` y `notices_available` verdaderos.

La respuesta confirma que el puente detecta el complemento offline, el publicador y su tabla de avisos. El servidor declara un máximo de 2147483648 bytes por archivo, 104857600 bytes en conjunto y 12 archivos. La aplicación mantiene su límite propio de 64 MiB por archivo y 100 MiB en conjunto. Quedan pendientes la autorización de una cuenta real, el envío integrado desde el ejecutable y la recuperación de avisos de esa cuenta.

Para funcionar requiere:

- WordPress 6.0 o posterior, PHP 7.4 o posterior y HTTPS.
- El complemento `uma-android-offline` 1.0.7, o una versión compatible con su protocolo 2.
- La ruta `POST /wp-json/mv-news/v1/publish`, proporcionada por el tema activo.
- Paso de la cabecera `Authorization` a PHP y exclusión de `/wp-json/uma-windows/v1/*` de la caché del servidor o CDN.

La versión de Windows reutiliza las reglas actuales de anuncios, planes, permisos y moderación de ese publicador. El tema completo que implementa la publicación no está incluido en este repositorio.

### Instalación del complemento ZIP

El sitio de destino ya tiene esta versión activa. Este procedimiento permite instalarla en otro entorno o volver a desplegar el mismo paquete cuando sea necesario.

1. Obtén `UMA-Windows-Bridge-0.1.0.zip` del artefacto de compilación. Para prepararlo manualmente desde `windows` en PowerShell:

   ```powershell
   Compress-Archive -Path wordpress/uma-windows-bridge -DestinationPath UMA-Windows-Bridge-0.1.0.zip
   ```

2. En la administración de WordPress, abre **Plugins → Añadir nuevo → Subir plugin**, selecciona ese ZIP, instálalo y actívalo. El ZIP debe contener la carpeta `uma-windows-bridge` en su raíz.
3. Comprueba [el estado del puente](https://unmillondeanuncios.online/wp-json/uma-windows/v1/status). La respuesta debe indicar versión 0.1.0, `offline_plugin_available`, `publisher_available` y `notices_available` verdaderos.
4. Completa la prueba con una cuenta de ensayo: autorización desde el navegador, envío de un borrador con imagen, consulta del recibo y recuperación de avisos.

El complemento solicita una aprobación expresa en el navegador y entrega un token limitado a la cuenta autorizada. El token permanece en el proceso principal y el almacenamiento protegido del ordenador. Para contratos, límites y revocación de conexiones, consulta [la documentación del puente](wordpress/README.md).

## Notificaciones y ejecución en segundo plano

La aplicación conserva su historial de avisos e implementa notificaciones nativas de Windows para los eventos previstos; su visualización real sigue pendiente de comprobación. El puente activo dispone de su tabla de avisos y está preparado para suministrar cambios del estado de las publicaciones del usuario y confirmaciones de recepción de sus envíos. La recuperación integrada de estos eventos con una cuenta real sigue pendiente de prueba.

La recepción remota se realiza mediante consultas autenticadas periódicas mientras la aplicación está ejecutándose. La comprobación se programa cada 60 segundos; una sincronización en curso o una conexión lenta pueden demorarla. Activar **Mantener en segundo plano** permite dejar el proceso en la bandeja del sistema al cerrar la ventana. **Salir** termina el proceso y detiene las consultas.

Los avisos pendientes se recuperan al volver a abrir la aplicación y conectarse. Esta versión no implementa FCM nativo para Windows, recepción con el programa completamente cerrado, recepción con el ordenador apagado, avisos de pagos ni avisos administrativos globales. El historial del puente comienza al activar el complemento y se conserva en el servidor durante 180 días.

## Arquitectura y diseño

| Componente | Implementación |
| --- | --- |
| Aplicación de escritorio | Electron 45.6.1; el ensayo real informó Node 24.23.0. |
| Persistencia | SQLite integrado en Node, WAL, migración de esquema y consultas parametrizadas. |
| Interfaz | HTML, CSS y JavaScript locales; esquema `uma://app`; contenido saneado con DOMPurify. |
| Aislamiento | Renderer sin Node, contexto aislado, sandbox y comunicación limitada al proceso principal. |
| Recursos visuales | Tema 23.51.49, cabecera original completa, 22 páginas, 93 imágenes y 345 hojas CSS independientes. |
| Conexión | HTTPS al dominio oficial desde el proceso principal, autorización en navegador y cola persistente. |
| Instalador | electron-builder 26.18.0, NSIS completo para Windows x64. |

Las hojas CSS se mantienen separadas porque la web define numerosos bloques independientes; concatenarlos podía impedir que se aplicasen los estilos posteriores. `scripts/prepare-assets.cjs` incorpora las rutas de `bundle.cssFiles` antes de los ajustes específicos de escritorio.

Hay textos de interfaz en español, francés, inglés, portugués, chino y árabe, con dirección RTL para árabe. La copia pública inicial está en español. Cuando un documento todavía no está descargado en el idioma elegido, se identifica su idioma original. No se considera terminada una revisión completa de las traducciones de todas las páginas.

## Instalador y archivos verificados

La [ejecución de Windows aprobada](https://github.com/santiagoncogo/un-millon-de-anuncios-online/actions/runs/47318579707) corresponde al commit `d9779457d613b323498a2f74ca77f1906d628910`. El artefacto `UMA-Windows-0.1.0-x64`, identificador `15831329390`, contiene el instalador, el complemento y los registros. Se contrastaron las huellas del artefacto completo y del instalador con GitHub Actions, y se calculó la huella individual del complemento extraído.

| Archivo | Tamaño verificado |
| --- | --- |
| `UMA-Windows-Setup-x64-0.1.0.exe` | 128196049 bytes; 122,26 MiB; 128,20 MB. |
| `UMA-Windows-Bridge-0.1.0.zip` | 11591 bytes. |

SHA-256 del instalador:

```text
60fc3c0bbdc57aa53146767b9489cb37d05a0421969ae2618b4d398a9040bfd4
```

SHA-256 del complemento ZIP:

```text
79b83b03b38ccd49e70b72921c0aa673a2e75a3d0d037bff8f6e11a7c723fbc4
```

En Windows puede comprobarse el archivo recibido con `Get-FileHash .\UMA-Windows-Setup-x64-0.1.0.exe -Algorithm SHA256`. El hash identifica el archivo entregado; el instalador todavía no dispone de firma digital de producción.

## Compilar y verificar

Para desarrollar o compilar se necesitan **Windows, Node.js 24, npm y Python con Pillow**. Estas herramientas son necesarias en el equipo de desarrollo; el instalador completo está diseñado para incluir el entorno que utiliza el usuario final.

Desde la raíz del repositorio, en PowerShell:

```powershell
cd windows
python -m pip install Pillow==12.0.0
npm ci --no-audit --no-fund
npm test
npm run test:smoke
npm run dist:win
```

`npm test` compila y ejecuta las pruebas de persistencia, sincronización y seguridad. `npm run test:smoke` abre Electron en modo de ensayo, comprueba el arranque offline y la persistencia, y guarda resultados en `test-results`. `npm run dist:win` vuelve a ejecutar las pruebas y compila el instalador sin publicarlo.

El instalador generado por esta versión se encuentra en:

```text
release/UMA-Windows-Setup-x64-0.1.0.exe
```

Para abrir el proyecto durante el desarrollo, usa `npm start`. `npm run pack:win` prepara la carpeta de aplicación; `npm run dist:portable` es un destino adicional que requiere sus propias verificaciones antes de distribuirse. La edición portátil no se declara probada.

El workflow [UMA Windows Offline](../.github/workflows/windows-offline.yml) ejecuta las pruebas en Windows, compila el instalador y comprueba Electron en desarrollo, empaquetado y después de instalarlo mediante NSIS `/S` en un directorio nuevo. Publica el artefacto `UMA-Windows-0.1.0-x64` con el instalador, el ZIP del puente, hashes SHA-256 y resultados de pruebas. Los artefactos están configurados con conservación de 14 días. La ejecución enlazada arriba completó estos pasos; no sustituye la aceptación manual pendiente en Windows 11.

### Actualizar la copia pública incluida

Los recursos actuales ya están incluidos. Para regenerarlos deliberadamente:

```powershell
python -m pip install lxml Pillow
python scripts/refresh-snapshot.py
npm run build
```

El capturador utiliza páginas públicas sin cookies ni credenciales, descarga las hojas del dominio oficial, conserva imágenes locales y registra versión y fecha. Esta operación actualiza exclusivamente los recursos de Windows.

## Actualizaciones y límites de esta entrega

El código de actualización existe, pero el canal automático queda inactivo mientras falten una dirección de distribución y el editor de firma en `update-policy.json`, además de los paquetes y la configuración de firma correspondientes. Ambos elementos están pendientes. El nombre del editor debe coincidir con el certificado de producción; todavía hace falta comprobar una actualización firmada de extremo a extremo.

La versión 0.1.0 se actualiza manualmente mediante una siguiente instalación comprobada. La conservación de datos entre instaladores reales sigue pendiente de ensayo en Windows.

Si el servidor responde `processing`, la aplicación conserva el mismo UUID y consulta su recibo. Una interrupción dentro del publicador puede dejar ese estado sin resolver: requiere revisión del servidor. El cliente no crea otro anuncio automáticamente para intentar superar esa situación.

Los favoritos son locales en esta primera versión. Su escritura en la cuenta web, los pagos, las traducciones completas y las pruebas nativas enumeradas en [ACCEPTANCE.md](docs/ACCEPTANCE.md) no se dan por finalizados.
