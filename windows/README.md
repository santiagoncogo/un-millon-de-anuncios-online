# Un Millón de Anuncios para Windows

**Versión 0.3.0 · 5 de diciembre de 2026 · Windows 11 x64**

Aplicación de escritorio con recursos incluidos, almacenamiento privado local y sincronización con el sitio oficial. La primera apertura permite consultar **22 páginas, 126 imágenes y 37 anuncios en español** sin descargar esos recursos. El instalador incluye el entorno de ejecución; el usuario no necesita Node.js, Python, Java ni un navegador adicional para abrir la aplicación.

Esta versión incorpora portable y MSIX de preparación, cuenta guardada, bienvenida persistente, intercambio de borradores Android, recordatorios locales, formularios traducidos y actualizaciones de páginas públicas completas. Conserva el diseño del proyecto y distingue el trabajo guardado de una publicación confirmada por WordPress.

Los resultados nativos y hashes de esta revisión están en [ACCEPTANCE-0.3.0.md](docs/ACCEPTANCE-0.3.0.md). El run **47552471330**, commit `fbb3d395c1a4eb966458b8cac98bb818b77359fd`, terminó correctamente: **161 pruebas Windows sin fallos ni omitidas y 43 aserciones PHP**, interoperabilidad Java Android, portable, actualización auténtica 0.2.0→0.3.0 y MSIX QA instalado con activación nativa y DPAPI. Se ejecutó en **Windows Server 2025**; Windows 11 físico, WACK, cuenta real y publicación Store siguen pendientes. Las cifras históricas de 0.2.0 están únicamente en [ACCEPTANCE-0.2.0.md](docs/ACCEPTANCE-0.2.0.md); no acreditan por sí solas esta versión reconstruida.

## Ediciones y perfiles

| Edición | Archivo previsto | Datos y actualización |
| --- | --- | --- |
| Instalador NSIS | `UMA-Windows-Setup-x64-0.3.0.exe` | Instala o actualiza la edición instalada. Conserva su perfil anterior. Actualización manual mientras no exista firma y canal automático de producción. |
| Portable | `UMA-Windows-Portable-x64-0.3.0.exe` | Abre sin asistente. Usa un perfil propio del usuario de Windows; sus datos no se guardan junto al EXE ni pasan a otro PC al copiarlo. |
| MSIX de prueba | `UMA-Windows-PackagingTest-x64-1.3.0.0.msix` | Identidad QA separada. Se usa para aceptación de empaquetado y activación, no para publicación en Microsoft Store. |
| MSIX de producción | Se genera con los datos exactos de Partner Center | Requiere identidad real, validaciones y presentación a la tienda. No se fabrica una identidad de editor. |

La aplicación usa versión **0.3.0**; el paquete MSIX usa **1.3.0.0**. NSIS, portable y MSIX conservan perfiles independientes. No hay migración automática de claves, borradores ni credenciales entre canales. UMA-Draft permite trasladar borradores concretos mediante una copia explícita.

La edición MSIX utiliza la identidad nativa de Windows; una variable de entorno no puede convertir un EXE en MSIX. El actualizador NSIS queda bloqueado en portable y MSIX. El inicio automático se ofrece sólo donde existe la integración correspondiente, actualmente la edición instalada.

## Funciones disponibles sin conexión

| Área | Alcance |
| --- | --- |
| Contenido incluido | Navegación de páginas, consulta de fotografías y búsqueda en el catálogo inicial. La captura empaquetada corresponde al tema 23.51.49. |
| Controles de páginas | Filtros sobre directorios, comunidad y empleo guardados; origen y destino manuales en transporte; preparación local del texto de contacto; carruseles y diálogo de WhatsApp. [Alcance de los controles](docs/PAGE-ACTIONS.md). |
| Borradores | Crear, editar, guardar y reabrir anuncios y adjuntos. Guardado automático y estados explícitos de envío. |
| Invitados | Preparar contenido sin cuenta. Después de autorizar una cuenta, **Copiar a esta cuenta** crea otro borrador y otros adjuntos cifrados con identificadores nuevos, conservando el original. |
| Cuenta | Consultar la última copia válida de perfil, anuncios, solicitudes y reservas recibida para esa cuenta. Cada sección conserva su fecha, estado y alcance. |
| Avisos y favoritos | Consultar avisos ya recibidos, marcas de lectura y favoritos locales. |
| Android | Importar/exportar UMA-Draft ZIP v1 sin iniciar sesión ni enviar anuncios. |
| Recordatorios | Programar un aviso para un borrador. Necesitan la aplicación abierta o en la bandeja; los vencidos se recuperan al reabrir. |
| Bienvenida y ajustes | Ocho pasos reanudables, idioma, país, tema, notificaciones, caché y pausa/reanudación de sincronización. |

La primera autenticación, la publicación efectiva, la moderación, los pagos y la recepción de información nueva requieren conexión y sus servicios. Un borrador guardado o un archivo importado no se presenta como anuncio publicado. La cola sólo procesa envíos elegidos por el usuario y conserva el UUID y el recibo confirmado del servidor.

Los precios, contadores y disponibilidad reflejan la fecha de la copia. Las páginas y catálogo aún no descargados en el idioma elegido pueden usar el español incluido con un aviso de idioma. Esto no equivale a tener traducido todo el contenido del sitio.

## Recorrido inicial

1. Abre el instalador o la edición portable elegida. La guía permite seleccionar idioma y país; su progreso se conserva al cerrarla.
2. En **Anuncios guardados**, busca dentro del catálogo local desde la primera apertura.
3. En **Publicar**, rellena el formulario y añade imágenes o vídeos. **Guardar borrador** conserva el trabajo sin publicarlo.
4. Si trabajaste como invitado, conecta tu cuenta cuando tengas Internet y usa **Copiar a esta cuenta**. El original invitado permanece disponible.
5. Revisa campos, archivos y consentimiento. **Enviar a revisión al conectar** requiere una sesión válida; la cola distingue guardado, pendiente, enviando, recibido y error.
6. Puedes retirar de la cola una operación que todavía no haya comenzado ningún intento. Una operación que pudo llegar al servidor mantiene su UUID y consulta el recibo.
7. En el editor puedes programar un recordatorio local o exportar una copia UMA-Draft. En Borradores puedes importar una copia Android.
8. Usa **Sincronizar ahora** o los controles de pausa/reanudación en Ajustes. Las pistas de conexión del sistema no sustituyen la comprobación real del servidor.

Si caduca la sesión, **Renovar conexión** conserva borradores y adjuntos y vuelve a solicitar autorización en el navegador. El token queda en el proceso principal y su almacenamiento protegido. Cambiar de cuenta no envía operaciones de otra cuenta.

## Archivos e intercambio con Android

El editor Windows admite hasta doce adjuntos, 64 MiB por archivo y 100 MiB en conjunto, sujetos también a los límites menores que imponga WordPress. Para intercambiar con Android se aplican los límites comunes más estrictos: **25.000.000 bytes por archivo, 100.000.000 bytes de adjuntos y 101.000.000 bytes por ZIP**.

UMA-Draft v1 admite JPEG, PNG, GIF, WebP, AVIF, MP4 y WebM. HEIC/HEIF, MOV y 3GP se rechazan explícitamente en Windows; el archivo original Android no se modifica. La importación comprueba estructura, tamaños, CRC, SHA-256 y formatos, crea identificadores nuevos, elimina consentimiento y estados de envío, y no añade el borrador a la cola. El mismo ZIP no duplica la copia para el mismo propietario mientras se conserve su recibo de importación.

**El ZIP exportado no está cifrado.** Contiene textos y adjuntos; no contiene contraseñas, sesiones, cuenta, catálogo, favoritos ni recordatorios. No es una copia completa de la aplicación. Detalles y prueba contra las clases Java Android originales: [DRAFT-TRANSFER.md](docs/DRAFT-TRANSFER.md).

## Páginas completas y control de caché

Las páginas descargadas guardan HTML saneado, cabecera, navegación, pie, clases, CSS, fuentes e imágenes admitidas en una generación completa por página e idioma. Se comprueba la revisión antes y después. Una descarga incompleta conserva la anterior; los hashes del manifiesto y de todos sus recursos se validan antes de mostrarla.

Se exige la prueba pública `X-UMA-Public-Cache: 1`. Una página retirada, privada, protegida o que redirige a una cuenta queda bloqueada en todos los idiomas. Esa marca sobrevive al reinicio y al borrado de caché; no se vuelve a mostrar el contenido incluido como alternativa de una página retirada. Una nueva descarga confirmada levanta la marca para su idioma.

**Liberar contenido descargado** cancela y espera la sincronización antes de limpiar. Conserva borradores, adjuntos, cuenta, cola y recordatorios. Puede volver al contenido empaquetado cuando la ruta siga siendo pública. El límite de caché cuenta generaciones y archivos temporales públicos además de imágenes; nunca se eliminan adjuntos privados para cumplirlo. Véase [PUBLIC-PAGES.md](docs/PUBLIC-PAGES.md).

## Cuenta, traducciones y recordatorios

El adaptador de cuenta admite V1 y V2/schema 1 del proyecto Android. Valida propietario, secciones, fechas y hasta 40 registros por colección. Conserva la última copia válida ante errores y no cambia su fecha por una sincronización general. Se distinguen datos recientes, antiguos, no comprobados, no disponibles y listas vacías confirmadas. Véase [ACCOUNT-OFFLINE.md](docs/ACCOUNT-OFFLINE.md).

La interfaz usa español, inglés, francés, portugués, chino y árabe, con RTL. Se incluyen los 33 rótulos del formulario, opciones comunes y 26 categorías principales en esos idiomas, y 249 países. Las 306 subcategorías conservan los nombres originales en español con aviso. El formulario dinámico del servidor y la jerarquía completa País→Barrio siguen pendientes.

Los recordatorios son locales, cifrados por propietario y distintos de los avisos del servidor: uno por borrador, hasta 100 por propietario y hasta 730 días de antelación. Se revisan en lotes de diez mientras el proceso está abierto, aunque la sincronización automática esté pausada. Al salir completamente no hay un servicio independiente; al reabrir se revisan los vencidos. Véase [OFFLINE-REMINDERS.md](docs/OFFLINE-REMINDERS.md).

## WordPress y estado del backend

Esta entrega prepara **UMA Windows Bridge 0.1.1; no lo despliega**. La comprobación histórica del 4 de diciembre correspondía al puente 0.1.0; no confirma qué versión esté activa ahora. La nueva versión prefiere `/uma-offline/v2/account` cuando la ruta está registrada y utiliza V1 sólo si V2 no existe. Nunca degrada a V1 tras un rechazo, error o respuesta malformada de V2.

Requiere WordPress 6.0+, PHP 7.4+, HTTPS, el complemento Android offline compatible con protocolo 2 y el publicador del tema `/mv-news/v1/publish`. La cabecera `Authorization` debe llegar a PHP; las rutas Windows privadas se excluyen de cachés. El puente conserva permisos, cuotas, moderación e idempotencia del publicador.

Para preparar el ZIP desde `windows`:

```powershell
Compress-Archive -Path wordpress/uma-windows-bridge -DestinationPath UMA-Windows-Bridge-0.1.1.zip
```

La instalación en WordPress es un paso separado. Primero se comprueban dependencias, autorización y recibos con una cuenta de ensayo; no se publican anuncios reales para completar pruebas automáticas. Contratos y pruebas aisladas: [wordpress/README.md](wordpress/README.md).

Los avisos remotos se consultan mientras el proceso está ejecutándose, con comprobaciones periódicas de hasta un minuto entre intentos y posibles demoras por conexión o trabajo en curso. La bandeja conserva el proceso abierto; **Salir** lo termina. No se implementa recepción FCM nativa con el programa cerrado ni se acredita entrega de pagos, SMS o avisos administrativos globales. La visualización manual de notificaciones Windows y la integración con una cuenta real se informan por separado.

## Datos y arquitectura

Electron 45.6.1 incluye el entorno Node. La interfaz se sirve localmente con sandbox, aislamiento de contexto, sin Node en el renderer y con IPC limitado. Las solicitudes HTTPS al dominio oficial se hacen desde el proceso principal; DOMPurify sanea de nuevo el contenido mostrado.

SQLite conserva datos estructurados y sus migraciones. Perfiles, borradores, favoritos privados, avisos, tokens, adjuntos y recordatorios usan cifrado; la clave de contenido se protege con `safeStorage`/DPAPI de Windows. La copia pública se guarda como contenido público local. La desinstalación está configurada para conservar los datos.

La protección pertenece al usuario de Windows. Copiar una carpeta a otro PC no traslada automáticamente la clave. Los ensayos Linux usan una clave sintética; únicamente las ejecuciones nativas Windows pueden acreditar recuperación DPAPI. La evidencia histórica de 0.2.0 no se mezcla con la aceptación 0.3.0.

## Compilar y verificar

Para desarrollo: Windows x64, Node.js 24, npm, Python con Pillow y un JDK para la prueba Java. El MSIX requiere además Windows SDK. Desde la raíz:

```powershell
cd windows
python -m pip install Pillow==12.0.0
npm ci --no-audit --no-fund
npm test
node tests/compatibility/verify-draft-interop.cjs
npm run test:smoke
npx electron-builder --win nsis portable --x64 --publish never
```

Resultados previstos: `release/UMA-Windows-Setup-x64-0.3.0.exe` y `release/UMA-Windows-Portable-x64-0.3.0.exe`. `npm start` abre el desarrollo; `npm run pack:win` genera una carpeta desempaquetada. Los scripts no publican una versión en una tienda.

El [workflow Windows](../.github/workflows/windows-offline.yml) ejecuta un job PHP aislado y otro de Windows: pruebas, interoperabilidad Java, arranque offline, compilación, portable, instalación del **0.2.0 auténtico**, actualización a **0.3.0**, reapertura con DPAPI y MSIX QA activado mediante Windows. Se comprueban el proceso real, PID y código de salida. Una prueba de proceso no equivale a reiniciar el sistema operativo ni desconectar físicamente un Windows 11.

Para verificar dos procesos independientes de un ejecutable Windows 0.3.0:

```powershell
$env:UMA_SMOKE_EXE = 'C:\ruta\UnMillonDeAnuncios.exe'
$env:UMA_EXPECTED_VERSION = '0.3.0'
$env:UMA_TEST_OUTPUT = Join-Path $PWD 'test-results/restart'
node scripts/electron-smoke.cjs --restart
```

Se utiliza un perfil sintético nuevo y separado: un proceso escribe y otro verifica sin crear de nuevo los datos. Incluye borradores, cola, adjuntos, cuenta, avisos leídos, bienvenida, importación Android y su recibo, colecciones privadas y recordatorio cifrado. La instalación/actualización y la instalación QA del MSIX sólo se permiten en runners efímeros, sin tocar perfiles reales del usuario.

Los artefactos CI contienen binarios, hashes, capturas y JSON de aceptación y se conservan 14 días. El ensayo de actualización depende del artefacto 0.2.0 original y su hash; si ya no está disponible o no coincide, se detiene. No sustituye el binario anterior por uno recompilado.

## Preparación de Microsoft Store

```powershell
npm run dist:msix:qa
```

Para un candidato de producción, copia `store/store-identity.example.json` a `store/store-identity.json`, introduce exclusivamente los identificadores públicos exactos de Partner Center y ejecuta `npm run dist:msix:store`. No se necesitan contraseñas ni claves privadas en ese archivo. El generador valida identidad y versión y se detiene ante datos ausentes o de ejemplo.

La firma temporal del ensayo sólo permite comprobar el paquete QA dentro del runner. MakeAppx, la instalación y el arranque no equivalen a WACK ni a certificación de Store. La identidad real, las pruebas manuales y la presentación siguen pendientes hasta que se acrediten. Véanse [store/SUBMISSION-NOTES.md](store/SUBMISSION-NOTES.md) y el registro de aceptación.

## Límites de la versión

El actualizador automático de la edición instalada permanece inactivo mientras falten el canal de distribución y la firma de producción. La actualización manual se realiza con el nuevo instalador y su perfil compatible. No se habilita una actualización sin verificar la firma.

Siguen pendientes funciones avanzadas del servidor y Android, incluidos favoritos bidireccionales, bandeja y preferencias V2 completas, recordatorios remotos, descargas selectivas, política sólo Wi-Fi/red medida, pagos y otras integraciones. La [matriz Android/Windows](docs/PARIDAD-ANDROID-WINDOWS.md) distingue cada alcance. Esta versión no se presenta como paridad total, APK nueva ni publicación en Microsoft Store.
