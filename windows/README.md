# Un Millón de Anuncios para Windows

**Aplicación 0.4.0 · 6 de diciembre de 2026 · Destino: Windows 11 x64**

La aplicación presenta la **vista de escritorio de la web** y guarda sus funciones de trabajo dentro del ejecutable. La captura incluida utiliza el tema **23.51.52**: **27 páginas públicas, 152 imágenes y 37 anuncios en español**, además de estilos, fuentes, formularios y motores locales. No necesita una descarga inicial para abrir esa copia, preparar anuncios como invitado o trabajar en el CRM personal. El entorno de ejecución está incluido; el usuario no necesita instalar Node.js, Python, Java ni otro navegador.

Las novedades de 0.4.0 son la composición de escritorio, el CRM personal disponible desde la primera apertura, la publicación invitada con consentimiento y cola cifrada, y los controles de bienvenida y permisos adaptados a Windows. El envío de lo guardado se realiza cuando hay conexión y autorización; una recepción pendiente de moderación se distingue de una publicación aprobada.

**Estado de esta revisión:** compilación y verificación locales en Linux. **No existe una nueva aceptación de Windows CI para 0.4.0.** La carga de esta revisión al repositorio público fue bloqueada por la revisión automática de aprobación. Las pruebas nativas de DPAPI, portable, actualización 0.3.0→0.4.0 y MSIX 1.4.0.0 están preparadas, pero siguen pendientes. Los resultados históricos de [0.3.0](docs/ACCEPTANCE-0.3.0.md) no acreditan los binarios de 0.4.0.

**Portable generado y verificado por extracción:** 142.065.074 bytes, SHA-256 `bede209d5e1bb864fbb06718145135cec91582b1eae6365ef3e18d532242c4a6`. El [registro de aceptación 0.4.0](docs/ACCEPTANCE-0.4.0.md) identifica pruebas, contenido, huellas y límites. Se compararon los 650 archivos distribuidos con el código verificado. La ejecución nativa de este binario en Windows sigue pendiente.

## Ediciones y perfiles

| Edición | Archivo previsto por la configuración | Datos y estado |
| --- | --- | --- |
| Instalador NSIS | `UMA-Windows-Setup-x64-0.4.0.exe` | Configuración de instalación y actualización preparada. La construcción local NSIS está pendiente por el bloqueo de Wine del entorno; instalación y actualización nativas desde 0.3.0 pendientes. |
| Portable | `UMA-Windows-Portable-x64-0.4.0.exe` | Compilación local en Linux. Abre sin asistente y usa un perfil propio del usuario de Windows; copiar el EXE no traslada su clave ni sus datos. Aceptación nativa 0.4.0 pendiente. |
| MSIX de prueba | `UMA-Windows-PackagingTest-x64-1.4.0.0.msix` | Plan de empaquetado con identidad QA separada. Construcción, instalación y activación nativas de esta versión pendientes. |
| Microsoft Store | Paquete con los identificadores reales de Partner Center | Requiere identidad de producción, validaciones y presentación. No está publicado ni certificado. |

La versión de la aplicación es **0.4.0** y la versión MSIX prevista es **1.4.0.0**. El portable de la tabla está generado; el instalador y los paquetes MSIX siguen siendo objetivos de construcción pendientes.

NSIS, portable y MSIX conservan perfiles independientes. No hay migración automática de claves o credenciales entre canales. La edición MSIX exige identidad nativa de Windows; una variable de entorno no convierte un EXE en MSIX. El actualizador NSIS queda bloqueado en portable y MSIX. El inicio automático sólo se ofrece donde existe la integración, actualmente la edición instalada.

## Funciones incluidas sin conexión

| Área | Alcance de 0.4.0 |
| --- | --- |
| Vista de escritorio | Cabecera y navegación horizontal del sitio, contenido amplio, formularios en columnas y CRM con navegación lateral y tablas. Las pantallas locales se integran en esa composición. |
| Contenido público | Consulta de las 27 páginas y 37 anuncios incluidos, fotografías locales, búsqueda y filtros sobre la copia guardada. Los precios, contadores y disponibilidad corresponden a su fecha de captura. |
| Controles de páginas | Filtros de directorios, comunidad y empleo; origen y destino manuales en transporte; preparación local del texto de contacto; carruseles y diálogo de WhatsApp. [Alcance](docs/PAGE-ACTIONS.md). |
| Anuncios de invitados | Formulario completo incluido, nombre y contacto, adjuntos, dos consentimientos separados y cola local sin cuenta. La transmisión usa el protocolo de invitado existente cuando vuelve la conexión. |
| CRM personal | Contactos, proveedores, productos, documentos comerciales, caja, existencias, tareas, borradores e informes CSV en este ordenador, sin primera descarga ni cuenta. |
| CRM de cuenta | Consulta y edición de la copia que esa cuenta preparó previamente con conexión, sesión WordPress y permisos reales. Los cambios pendientes conservan identidad y versión. |
| Borradores de cuenta | Crear, editar y guardar anuncios y adjuntos. Su envío por el puente de cuenta requiere una sesión autorizada y conexión. |
| Cuenta guardada | Última copia válida de perfil, anuncios, solicitudes y reservas, con fecha, estado y alcance por sección. |
| Avisos, favoritos y recordatorios | Historial ya recibido, favoritos locales y recordatorios cifrados. Los recordatorios necesitan el proceso abierto o se revisan al reabrir. |
| Android | Importar y exportar UMA-Draft ZIP v1 por elección del usuario; la importación no inicia sesión ni autoriza el envío. |
| Bienvenida y permisos | Ocho pasos reanudables, idioma, país, elección de notificaciones, permanencia en bandeja y acceso a los ajustes de notificaciones de Windows. |

La instalación contiene las páginas y los motores locales, no una copia de todos los servicios del servidor. La primera autenticación de cuenta, la preparación de un CRM de cuenta, la recepción de información nueva, la publicación efectiva, la moderación y los pagos necesitan conexión y sus servicios.

Las páginas de vídeos incluyen su contenido público y las imágenes o pósteres disponibles en la captura. **No se descargan todos los vídeos públicos dentro del instalador.** Mostrar un póster sin conexión no acredita que el vídeo pueda reproducirse sin red. Las funciones conectadas de terceros, como WhatsApp, mapas o pagos, conservan esa dependencia.

## Primer uso

1. Abre la aplicación y elige idioma y país. Puedes cerrar la bienvenida y retomarla después. Decide si deseas notificaciones y mantener la aplicación en la bandeja.
2. Consulta las páginas incluidas y el catálogo local. El escritorio mantiene la navegación y composición de la web.
3. Abre **Mi CRM en este ordenador** para crear tus primeras fichas. No hace falta conectar una cuenta para este espacio personal.
4. En **Publicar**, prepara el anuncio, añade sus archivos y completa los datos de contacto. Guardarlo conserva el trabajo sin autorizar su transmisión.
5. Para enviar como invitado, acepta por separado la responsabilidad del contenido y la posibilidad de que el equipo cree tu cuenta tras verificar el contacto. Pulsa la acción de enviar; la cola queda guardada aunque no haya red.
6. Cuando vuelva la conexión, la sincronización procesa los envíos autorizados. **Guardado para enviar**, **recibido para revisión** y **aprobado** son estados diferentes. El proceso administrativo y la publicación no ocurren dentro del ordenador sin conexión.
7. Para usar el **CRM de mi cuenta**, conecta primero tu cuenta y su sesión WordPress, prepara la copia y confirma el desbloqueo cuando se solicite. Sólo se descargan y modifican datos autorizados.
8. En Ajustes puedes pausar, reanudar o sincronizar manualmente; en el editor puedes programar un recordatorio o exportar una copia UMA-Draft.

Antes del primer intento se puede retirar un anuncio de la cola. Si se retira y autoriza de nuevo mientras se prepara la conexión, la operación anterior termina y la nueva autorización espera al siguiente ciclo. Después de un intento de resultado incierto, la aplicación conserva su identidad y consulta el recibo antes de reanudar.

**Copiar a esta cuenta** sigue disponible para copiar un borrador invitado a una cuenta autorizada: crea otro borrador y otros archivos cifrados, conserva el original y no autoriza por sí sola un envío. No es un requisito para la nueva publicación invitada.

## Publicación invitada

El proceso principal implementa el contrato real de **uma-guest-publishing 1.1.2**: `umagp_context`, `umagp_status` y `umagp_submit` en `admin-ajax.php`. La cookie invitada y los recibos privados están separados de las sesiones de cuenta. Campos, fotografías, vídeos, clave idempotente y confirmación se conservan cifrados; las credenciales no se entregan al renderizador.

El anuncio necesita nombre, contacto válido, los campos obligatorios, una imagen principal y ambas aceptaciones explícitas. El correo es opcional; si se introduce, debe ser un correo real. Las solicitudes de diseño publicitario se conservan para revisión del equipo cuando cumplen el contrato del formulario.

Una respuesta perdida recupera la misma solicitud por clave y huella del contenido. Reiniciar la aplicación no crea otra identidad. La cola invitada conserva su propietario al iniciar sesión en una cuenta. Una respuesta sólo se muestra como recibida después de validar su referencia; la creación de cuenta y la aprobación dependen del servidor y del equipo. Si la activación está disponible, **Crear mi contraseña** abre su dirección privada únicamente por acción explícita.

El 6 de diciembre se comprobó la ruta pública y la preparación del contexto invitado del sitio: el servicio respondió habilitado. **No se envió un anuncio real ni se ejecutó una aprobación o creación de cuenta real durante las pruebas.** Véase [GUEST-PUBLISHING.md](docs/GUEST-PUBLISHING.md).

## CRM personal y CRM de cuenta

**Mi CRM en este ordenador** funciona desde la primera apertura sin red. El invitado y cada cuenta disponen de espacios personales separados. Se guardan también formularios incompletos; cerrar y reabrir conserva el trabajo. Exportar CSV utiliza el diálogo nativo y neutraliza valores interpretables como fórmulas sin modificar las fichas originales.

**CRM de mi cuenta** requiere una primera conexión para verificar identidad y permisos y descargar sus datos. Utiliza una sesión WordPress separada; el token Bearer del puente Windows no sustituye esa sesión. La autorización de desbloqueo del servidor puede caducar y exigir otra confirmación antes del siguiente envío. Una revocación confirmada bloquea la copia de cuenta; una reducción de permisos no permite seguir enviando con el alcance anterior.

La copia explícita del espacio personal al CRM autorizado conserva relaciones y originales y evita duplicar la misma importación. Los comandos sincronizados mantienen UUID, cuerpo definitivo y versión. Una edición durante un envío se conserva para una operación posterior; los conflictos quedan disponibles para revisión. Las solicitudes administrativas preparadas localmente no conceden usuarios, permisos ni aprobaciones sin autorización del servidor.

Se reutilizan los motores, estilos y traducciones del módulo **uma-msv-crm 1.4.1** recuperado de las fuentes Android **1.5.3**, con adaptación de la interfaz al proceso principal Windows. Los archivos originales y hashes están en [PROVENANCE.json](renderer/crm/PROVENANCE.json). Contrato, seguridad y pruebas: [CRM-OFFLINE.md](docs/CRM-OFFLINE.md).

## Archivos e intercambio con Android

El editor local admite hasta doce adjuntos, 64 MiB por archivo y 100 MiB en conjunto. Cada canal aplica además sus límites más estrictos:

| Uso | Límites relevantes |
| --- | --- |
| Envío invitado | JPG, PNG, WebP o GIF; vídeos MP4 o WebM; imagen principal obligatoria. Como máximo 10 MiB por imagen, 30 MiB por vídeo y 64 MiB en total, o el límite menor comunicado por el servidor. El almacén Windows conserva el máximo de 12 archivos. |
| Envío de cuenta | Límites del editor y los que confirme el publicador WordPress. |
| UMA-Draft v1 | 25.000.000 bytes por archivo, 100.000.000 de adjuntos y 101.000.000 por ZIP. Admite JPEG, PNG, GIF, WebP, AVIF, MP4 y WebM; HEIC/HEIF, MOV y 3GP se rechazan explícitamente en Windows. |

Importar un ZIP comprueba estructura, CRC, SHA-256, formatos y tamaños; crea identificadores nuevos, elimina consentimientos y estados de envío, y conserva el original. Repetir la misma importación para el mismo propietario no duplica la copia mientras se conserve su recibo.

**El ZIP exportado no está cifrado.** Contiene textos y adjuntos, no contraseñas, sesiones, catálogo, CRM, favoritos ni recordatorios. No es una copia completa de la aplicación. La prueba Java de intercambio sigue anclada a las clases originales Android **1.4.2** incluidas en su fixture; el uso de módulos Android 1.5.3 para CRM e invitados no cambia esa referencia de prueba. Véase [DRAFT-TRANSFER.md](docs/DRAFT-TRANSFER.md).

## Páginas completas, idiomas y permisos

Las páginas públicas guardan HTML saneado, cabecera, pie, clases, CSS, fuentes e imágenes admitidas en una generación completa por página e idioma. Se valida la revisión antes y después y se comprueban los hashes antes de mostrarla. Una descarga incompleta conserva la copia anterior.

Se exige el marcador público `X-UMA-Public-Cache: 1`. Una página retirada o privada queda bloqueada y esa marca sobrevive al reinicio y a la limpieza; no se recupera una copia incluida de contenido retirado. **Liberar contenido descargado** espera la cancelación y conserva borradores, adjuntos, cuenta, CRM, cola y recordatorios. Véase [PUBLIC-PAGES.md](docs/PUBLIC-PAGES.md).

La interfaz, los nuevos campos de invitado y el CRM incluyen español, inglés, francés, portugués, chino y árabe. Se mantienen RTL, categorías principales y 249 países. Las subcategorías originales y el contenido público que no tenga una copia en el idioma elegido pueden permanecer en español, con aviso. No se promete traducción completa del catálogo ni una jerarquía completa País→Barrio.

Los permisos se adaptan a Windows: activar o posponer notificaciones, solicitar un aviso de prueba, abrir los ajustes del sistema y elegir permanencia en bandeja. La aplicación no puede concederse un permiso que Windows haya bloqueado. Los archivos se eligen mediante diálogos nativos; no se simula un permiso global de almacenamiento Android. No hay GPS, cámara o micrófono activos por instalar el programa. Los avisos requieren el proceso abierto o en la bandeja; **Salir** lo termina. Véase también [OFFLINE-REMINDERS.md](docs/OFFLINE-REMINDERS.md).

## WordPress y servicios

| Servicio | Estado y dependencia |
| --- | --- |
| UMA Windows Bridge 0.1.1 | Preparado en este proyecto, no desplegado por esta entrega. Da acceso de cuenta, publicador y avisos. Prefiere V2 cuando existe y no degrada a V1 tras una denegación o un fallo de V2. |
| Publicador invitado 1.1.2 | Contrato real implementado; ruta y contexto públicos comprobados sin enviar anuncios. La moderación y creación de cuenta siguen en el servidor. |
| CRM 1.4.1 | Motores locales recuperados de Android 1.5.3. El CRM de cuenta necesita módulo, sesión, desbloqueo y permisos válidos en WordPress; no se acredita una sincronización real de producción en esta entrega. |

Un fallo de la ruta pública de versión no impide intentar CRM e invitados con sus servicios independientes. La aplicación mantiene el error de versión y no amplía entonces la descarga de catálogo. El indicador de conexión exige una respuesta HTTP real; terminar una operación puramente local no lo cambia a conectado.

La instalación del ejecutable no despliega complementos en WordPress. El ZIP del puente puede prepararse desde `windows`:

```powershell
Compress-Archive -Path wordpress/uma-windows-bridge -DestinationPath UMA-Windows-Bridge-0.1.1.zip
```

El puente necesita WordPress 6.0+, PHP 7.4+, HTTPS, el complemento Android offline compatible con protocolo 2 y el publicador del tema. Permisos, cuotas y moderación se mantienen en el servidor. Detalles: [wordpress/README.md](wordpress/README.md) y [ACCOUNT-OFFLINE.md](docs/ACCOUNT-OFFLINE.md).

## Datos y arquitectura

Electron 45.6.1 incluye Node. El renderizador local tiene sandbox y aislamiento de contexto, sin Node y con IPC limitado. Las solicitudes al sitio oficial salen del proceso principal. El contenido mostrado se sanea y las sesiones de cuenta, CRM e invitado permanecen separadas.

SQLite y archivos locales conservan perfiles, borradores, adjuntos, avisos, favoritos privados, CRM y recordatorios cifrados. El diseño protege la clave de contenido con `safeStorage`/DPAPI en Windows. **Los ensayos locales Linux utilizan una clave sintética y no acreditan DPAPI de 0.4.0.** La desinstalación está configurada para conservar datos; cada canal mantiene su perfil.

La protección pertenece al usuario de Windows: copiar una carpeta a otro ordenador no traslada automáticamente la clave. Los archivos corruptos no se sustituyen por una base vacía y un fallo de guardado debe mostrarse antes de cerrar o cambiar de cuenta.

## Compilar y verificar

Para desarrollo Windows: Node.js 24, npm, Python con Pillow y un JDK para la prueba Java. MSIX necesita además Windows SDK. Desde la raíz:

```powershell
cd windows
python -m pip install Pillow==12.0.0
npm ci --no-audit --no-fund
npm test
node tests/compatibility/verify-draft-interop.cjs
npm run test:smoke
npx electron-builder --win nsis portable --x64 --publish never
```

Los objetivos son `release/UMA-Windows-Setup-x64-0.4.0.exe` y `release/UMA-Windows-Portable-x64-0.4.0.exe`. `npm start` abre desarrollo y `npm run pack:win` genera la carpeta desempaquetada. La compilación cruzada local en Linux y sus capturas no se presentan como ejecución del EXE en Windows. El portable utiliza la compilación local en Linux; la generación NSIS sigue pendiente por el bloqueo de Wine del entorno. Las capturas 0.4.0 de 1440 × 900 son de Electron en Linux, no de un EXE o MSIX ejecutado en Windows.

El [workflow Windows preparado](../.github/workflows/windows-offline.yml) contiene pruebas, interoperabilidad Java, arranque offline, portable, instalación del **0.3.0 auténtico**, actualización a **0.4.0**, reapertura con DPAPI y aceptación MSIX. La base 0.3.0 está fijada al run `47552471330`, artefacto `15946706932` y hashes originales en [electron-upgrade.cjs](scripts/electron-upgrade.cjs); no se sustituye por una reconstrucción. Si falta o no coincide, el ensayo se detiene.

Para ejecutar la comprobación preparada de dos procesos con un ejecutable Windows 0.4.0:

```powershell
$env:UMA_SMOKE_EXE = 'C:\ruta\UnMillonDeAnuncios.exe'
$env:UMA_EXPECTED_VERSION = '0.4.0'
$env:UMA_TEST_OUTPUT = Join-Path $PWD 'test-results/restart'
node scripts/electron-smoke.cjs --restart
```

El ensayo utiliza un perfil sintético separado. Un proceso escribe y otro verifica los mismos datos sin recrearlos. Las nuevas fases incluyen anuncio invitado autorizado, adjunto cifrado, identidad de envío y fichas de CRM personal con cero intentos de red. Las pruebas de instalación y MSIX se limitan a entornos efímeros; no se ejecutan sobre perfiles reales del usuario.

### Evidencia actual e histórica

| Evidencia | Qué acredita |
| --- | --- |
| Suite local 0.4.0 | 226 pruebas aprobadas, 0 fallos y 1 omitida que requiere el kernel de Windows. Comprueba código, recursos, cifrado con clave de ensayo, formularios, colas y protocolos controlados. |
| Intercambio y renderer locales | Interoperabilidad Java Android aprobada y 20 indicadores de aceptación de la interfaz de producción correctos en Electron Linux. Capturas de inicio, catálogo, CRM y ajustes a 1440 × 900. |
| PHP de esta revisión | No se modificó el puente y no se ejecutaron pruebas PHP nuevas porque faltaba el runtime local. Las 43 aserciones anteriores son históricas. |
| Compilación Windows desde Linux | Generación de los artefactos indicados en la entrega. No acredita instalación, DPAPI, notificaciones visibles, actualización ni activación MSIX en Windows. |
| Windows nativo 0.4.0 | **Pendiente.** No se ha ejecutado un nuevo Windows CI para esta revisión. |
| [Aceptación histórica 0.3.0](docs/ACCEPTANCE-0.3.0.md) | Run `47552471330`, commit `fbb3d395c1a4eb966458b8cac98bb818b77359fd`: 161 pruebas Windows, 43 aserciones PHP, portable, actualización 0.2.0→0.3.0 y MSIX QA 1.3.0.0 en Windows Server 2025. Describe exclusivamente esos binarios anteriores. |

No se publican anuncios ni se crean cuentas reales para completar las pruebas automáticas. Una reapertura del proceso tampoco equivale a reiniciar Windows o desconectar físicamente un equipo Windows 11.

## Preparación de Microsoft Store y límites

En un entorno Windows con SDK:

```powershell
npm run dist:msix:qa
```

El paquete previsto es **1.4.0.0**. Su generación y aceptación nativas están pendientes en esta revisión. Para producción, `store/store-identity.json` debe contener exclusivamente los identificadores públicos exactos de Partner Center; `npm run dist:msix:store` valida esos datos y se detiene ante ejemplos o valores ausentes. No se necesitan contraseñas ni claves privadas en ese archivo.

MakeAppx, firma de ensayo y activación QA no equivalen a WACK o certificación. Siguen pendientes identidad de producción, paquete aprobado, aceptación manual Windows 11 y presentación a Store. Los documentos y capturas de Store que identifican 0.3.0 son antecedentes de esa versión, no evidencia de 0.4.0.

El actualizador automático sigue inactivo sin canal y firma de producción. No se promete paridad completa con Android: permanecen parciales favoritos bidireccionales, bandeja y preferencias V2 completas, recordatorios remotos, descargas selectivas, política de red medida, GPS, pagos y otras integraciones. La [matriz Android/Windows](docs/PARIDAD-ANDROID-WINDOWS.md) separa lo implementado, lo preparado y lo pendiente. Esta entrega tampoco publica una APK nueva.
