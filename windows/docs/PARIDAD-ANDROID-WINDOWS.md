# Android y Windows: alcance de la versión 0.4.0

Windows continúa el proyecto Un Millón de Anuncios con **aspecto de escritorio** y funciones de trabajo local recuperadas de Android. APK y EXE siguen siendo productos distintos: comparten motores, contratos y formatos concretos, pero no un único binario, todas las integraciones ni las claves privadas de sus sistemas operativos.

La referencia de los módulos nuevos es **Android 1.5.3**: CRM `uma-msv-crm` **1.4.1** y publicador invitado **1.1.2**. La prueba Java de UMA-Draft continúa utilizando las clases originales Android **1.4.2**, árbol `8821e7f9a7083430d45bfb509b90af61e590a7bb`, identificadas en su fixture. No se atribuye a esa prueba una ejecución de APK 1.5.3 ni una validación física Android.

**Estado de la revisión:** código y ensayos locales en Linux; no existe una nueva ejecución Windows CI de 0.4.0. La subida al repositorio público fue bloqueada por revisión automática de aprobación. Los controles nativos están preparados, pero DPAPI, portable, actualización 0.3.0→0.4.0 y MSIX 1.4.0.0 siguen pendientes de aceptación específica. La evidencia anterior de 0.3.0 sólo acredita esa versión.

## Funciones implementadas en Windows

«Implementado» describe el alcance del código y sus comprobaciones locales; no significa que haya pasado aceptación física Windows o una operación real de producción.

| Área | Estado Windows 0.4.0 | Alcance real |
| --- | --- | --- |
| Primera apertura offline | Implementado | 27 páginas públicas, 152 imágenes y 37 anuncios en español del tema 23.51.52; estilos, fuentes, editor, invitado y CRM incluidos sin primera descarga. |
| Diseño y navegación | Implementado en vista de escritorio | Cabecera y navegación horizontal del sitio, anchura de contenido de escritorio, formularios en columnas y CRM con navegación lateral, tablas y diálogos. No se conserva como interfaz principal una composición de teléfono. |
| Catálogo y búsqueda | Implementado | Búsqueda y filtros sobre lo guardado. No representa anuncios nuevos ni precios o disponibilidad posteriores a la captura. |
| Páginas completas | Implementado | Actualización atómica por página/idioma con HTML, CSS, fuentes, imágenes y hashes; conserva la generación anterior ante una descarga incompleta. |
| Vídeos públicos | Parcial | Páginas y pósteres o miniaturas disponibles en la captura. El instalador no incorpora todos los vídeos públicos ni acredita su reproducción offline completa. |
| Borradores y adjuntos | Implementado | Crear, editar, guardar y reabrir contenido privado local. Guardar o importar no autoriza la transmisión. Los canales de cuenta e invitado tienen requisitos y límites distintos. |
| Publicación invitada sin cuenta | Implementado | Nombre y contacto, imagen principal, campos del anuncio, dos consentimientos separados, cola cifrada y envío mediante el protocolo 1.1.2 al volver la conexión. No exige copiar previamente a una cuenta autorizada. |
| Moderación y creación de cuenta invitada | Integración preparada y protocolo probado con respuestas controladas | Recibo privado, consulta de estado, recuperación tras respuesta perdida y activación explícita cuando el servidor la ofrece. La aprobación y la creación de cuenta ocurren en el servidor; no se ejecutaron con datos reales durante las pruebas. |
| Copia de borrador invitado a cuenta | Implementado | Acción explícita que crea otro borrador y otros archivos, conserva el original y no autoriza por sí sola el envío. Es una alternativa al flujo invitado, no su requisito. |
| CRM personal | Implementado desde primera apertura | Espacio por propietario sin cuenta ni descarga previa: contactos, proveedores, productos, documentos, caja, existencias, tareas, borradores e informes CSV. Conservación cifrada y guardado antes de cerrar. |
| CRM de cuenta | Implementado, primera preparación conectada | Copia de datos y permisos obtenidos con identidad y sesión WordPress reales. Después permite consulta y cambios locales autorizados; transmite comandos idempotentes al recuperar conexión. |
| Permisos y conflictos CRM | Implementado en el contrato local | Aislamiento de propietarios, bloqueo tras revocación confirmada, reducción de alcance, revisión explícita de conflictos y copia personal→cuenta sin duplicación. Las propuestas locales no conceden permisos administrativos. |
| Intercambio Android ↔ Windows | Implementado para UMA-Draft v1 | Nuevo borrador al importar, sin sesión, consentimiento ni cola. Compatibilidad del formato comprobada mediante el lector y escritor Java del fixture Android 1.4.2. |
| Cuenta guardada | Implementado | Contratos V1 y V2/schema 1 para perfil, anuncios, solicitudes y reservas; fechas y estados por sección y hasta 40 registros por colección. |
| Recordatorios | Implementado localmente | Cifrados por propietario. Necesitan el proceso abierto o se revisan al reabrir; no se sincronizan como recordatorios remotos Android. |
| Centro de avisos | Implementado parcialmente | Historial local, lecturas y consulta al puente al conectar. No incluye la bandeja V2 completa ni FCM nativo con el programa cerrado. |
| Reconexión | Implementado | Pausa, acción manual, comprobación HTTP y recuperación de recibos. Un fallo de la ruta de versión no bloquea los servicios independientes de CRM e invitados. |
| Bienvenida y permisos Windows | Implementado | Ocho pasos reanudables, idioma, país, elección de notificaciones, aviso de prueba, ajustes del sistema y bandeja. Los diálogos de archivos sustituyen el permiso de almacenamiento Android; no conceden GPS, cámara ni micrófono. |
| Idiomas y países | Parcial en el contenido, incluido en los controles | Interfaz ES/EN/FR/PT/ZH/AR, RTL, nuevas etiquetas de invitado y CRM, categorías principales y 249 países. Subcategorías y páginas sin otra copia pueden conservar español con aviso. |
| Formularios | Esquema incluido | Validación local y conservación de campos antiguos para revisión. No sustituye todo el contrato dinámico V2 ni las decisiones comerciales del servidor. |
| Archivos privados | Implementado; aceptación Windows pendiente | SQLite y archivos cifrados; protección DPAPI prevista para la clave Windows. Linux usa clave de ensayo y no acredita DPAPI de 0.4.0. |

## Distribución: preparación y evidencia

| Canal o comprobación | Estado de 0.4.0 |
| --- | --- |
| Portable x64 | Compilación local en Linux; los archivos, resultado y hashes definitivos deben identificarse en la entrega. Aceptación del EXE sobre Windows pendiente. |
| Instalador NSIS x64 | Configuración preparada. La construcción local está pendiente por el bloqueo de Wine del entorno; no se acredita instalación ni actualización nativa de 0.4.0. |
| Actualización desde 0.3.0 | Ensayo preparado con el instalador auténtico, run `47552471330`, artefacto `15946706932` y hashes fijados. No se sustituye la base por una recompilación. Ejecución 0.3.0→0.4.0 pendiente. |
| MSIX QA 1.4.0.0 | Scripts y versión preparados; construcción mediante Windows SDK, instalación, activación nativa y persistencia pendientes. |
| Capturas de 0.4.0 | Las capturas de desarrollo son Electron en Linux, a 1440 × 900 cuando así lo identifica el informe. No se presentan como Windows nativo ni MSIX instalado. |
| Windows 11 físico | Instalación limpia, uso manual, desconexión física, reinicio, accesibilidad y notificaciones pendientes. |
| Microsoft Store | Ficha y empaquetado en preparación. Identidad de producción, WACK, certificación y envío pendientes; no publicado. |

Los documentos de Store y registros que identifican 0.3.0 son históricos. Un resultado correcto de aquella versión no acredita los motores, recursos o binarios nuevos de 0.4.0.

## Compatibilidad que se comprueba

### Invitados

La implementación usa el contrato existente de `uma-guest-publishing` 1.1.2. La huella incluye campos permitidos y bytes de los adjuntos, con la misma forma canónica del cliente Android. La clave de envío se guarda antes de transmitir y no se cambia ante una respuesta perdida. Retirar y reautorizar un anuncio durante la preparación invalida la operación anterior; no puede reclamar ni modificar la nueva cola.

Las pruebas controladas verifican consentimientos, multipart, sesiones, errores, reinicio, pérdida de confirmación y moderación. La ruta pública y el contexto reales del sitio se comprobaron el 6 de diciembre sin enviar anuncios. Esa comprobación no acredita publicación, aprobación o creación de cuenta reales. Véase [GUEST-PUBLISHING.md](GUEST-PUBLISHING.md).

### CRM

Los motores `offline-core.js` y `offline-runner.js`, los estilos y las traducciones CRM 1.4.1 se incluyen desde Android 1.5.3 con hashes de origen. La adaptación Windows conecta formularios con el proceso principal y el almacenamiento cifrado. Las pruebas locales cubren reinicio, pérdida de respuesta, edición durante envío, cambios y revocaciones de permisos, conflictos y exportación. La copia de cuenta sólo se prepara con sesión WordPress y permiso; el espacio personal no adquiere por ello permisos remotos. Véase [CRM-OFFLINE.md](CRM-OFFLINE.md).

### Formatos y contenido

La prueba de intercambio compila y ejecuta `DraftArchive.java` y `DraftFields.java` originales del fixture Android 1.4.2. Comprueba importación, reapertura cifrada, recibo contra duplicados, exportación y lectura de los mismos bytes. Acredita ese formato y esas clases, no una APK instalada en un teléfono. Véase [DRAFT-TRANSFER.md](DRAFT-TRANSFER.md).

Las vistas de cuenta comprueban propietario, secciones y fechas del contrato Android. Un fallo no convierte una copia antigua en actual ni permite a una cuenta abrir datos de otra. Véase [ACCOUNT-OFFLINE.md](ACCOUNT-OFFLINE.md).

Las páginas públicas exigen `X-UMA-Public-Cache: 1` y conservan los bloqueos de contenido retirado o privado. La actualización es atómica por página, no una transacción global de todas las páginas. Véase [PUBLIC-PAGES.md](PUBLIC-PAGES.md).

## Antecedente nativo 0.3.0

El run **47552471330**, commit `fbb3d395c1a4eb966458b8cac98bb818b77359fd`, aprobó **161 pruebas Windows** y **43 aserciones PHP** para **0.3.0**, además de la interoperabilidad Java, portable, actualización **0.2.0→0.3.0** y MSIX QA **1.3.0.0** con DPAPI. Se ejecutó en Windows Server 2025. Sus informes y hashes están en [ACCEPTANCE-0.3.0.md](ACCEPTANCE-0.3.0.md).

Ese registro permanece intacto y se usa como antecedente y base de actualización. **No hubo una ejecución nueva equivalente para 0.4.0 en esta entrega.** La prueba preparada para 0.4.0 sólo se considerará aceptada cuando existan sus propios ejecutables e informes nativos.

## Funciones parciales o pendientes

- Sincronización bidireccional de favoritos, preferencias remotas de avisos y bandeja V2 completa con sus cursores y conflictos.
- Recordatorios del servidor, recepción FCM nativa y notificaciones después de cerrar totalmente el proceso.
- Descargas selectivas por página o idioma, política de redes medidas y descarga completa de vídeo público.
- Formulario dinámico V2, cambios remotos de términos, cuotas y reglas comerciales. El servidor conserva la decisión final sobre cada envío.
- Jerarquía completa País→Barrio, GPS y disponibilidad geográfica en tiempo real.
- Pagos, correo, WhatsApp/SMS y autenticación Microsoft/Apple, sujetos a servicios y configuración propios.
- Validación de extremo a extremo con una cuenta real: autorización, CRM de cuenta, publicación invitada y de cuenta, moderación, activación y avisos. Las pruebas automáticas no crean anuncios, cuentas o mensajes reales.
- Publicación de una nueva APK, validación física Android, aceptación nativa Windows 0.4.0, prueba manual Windows 11 y publicación en Microsoft Store.

**UMA Windows Bridge 0.1.1 está preparado y no se ha desplegado por esta entrega.** La recuperación de fuentes CRM e invitado tampoco se presenta como un despliegue de complementos. Se deben distinguir la versión incluida, la versión observada en cada servicio y la que haya sido efectivamente validada con una cuenta real.

## Separación y límites de datos

La captura Windows corresponde al tema 23.51.52 y su propia fecha. No se supone que tenga el mismo número de recursos que una captura Android ni que represente el sitio en tiempo real. Páginas, imágenes y anuncios incluidos tampoco significan que se hayan descargado todos los documentos o vídeos del servidor.

Instalador, portable y MSIX mantienen perfiles independientes. No existe migración automática de claves entre canales, usuarios Windows u ordenadores. UMA-Draft copia borradores compatibles; no es una copia completa de CRM, cuenta, avisos, configuración o cola. Su ZIP exportado no está cifrado, aunque los datos privados internos sí usan protección local.

La equivalencia se declara por función, contrato y prueba concreta. **0.4.0 no se presenta como paridad total con Android.**
