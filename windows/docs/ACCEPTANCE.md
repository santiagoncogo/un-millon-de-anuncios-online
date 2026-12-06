# Registro de aceptación — Windows 0.1.0

**Fecha de referencia: 4 de diciembre de 2026 · zona horaria: Africa/Malabo.**

Este documento registra las comprobaciones realizadas sobre la versión 0.1.0 y sus límites. La [ejecución de Windows aprobada](https://github.com/santiagoncogo/un-millon-de-anuncios-online/actions/runs/47318579707) probó el commit `d9779457d613b323498a2f74ca77f1906d628910` en **Windows Server 2025 Datacenter 10.0.26100**. Windows 11 es el sistema de uso previsto y todavía requiere la aceptación manual indicada más abajo.

## Estado comprobado

| Área | Resultado registrado | Alcance de la evidencia |
| --- | --- | --- |
| TypeScript | Correcto | Compilación del código de la aplicación. |
| Persistencia | 16 pruebas superadas en Windows | SQLite, reapertura, cuentas, cifrado inyectado, borradores de invitado, cola, límites de archivos y recibos. |
| Sincronización | 12 pruebas superadas en Windows | Casos controlados del motor con respuestas simuladas; no son publicaciones realizadas en producción. |
| Seguridad del cliente | 7 pruebas superadas en Windows | Validaciones cubiertas por la suite; no equivale a una auditoría integral del producto. |
| Puente WordPress | 33 aserciones aisladas correctas | Código PHP real y protocolo Android dentro de un entorno de prueba con funciones de WordPress y publicador controlados. |
| Arranque real de Electron | Superado en Linux | Electron 45.6.1, Node 24.23.0; interfaz, navegación y persistencia en el modo de ensayo. |
| Arranque real de Electron en Windows | Tres ensayos superados | Desarrollo, `win-unpacked` y aplicación instalada en Windows Server 2025. |
| Protección de clave en Windows | DPAPI real comprobado | Los tres ensayos registran `keyProtection: "windows-dpapi"` y `protectedKeyReopened: true`. |
| Recursos iniciales | Comprobados | Tema 23.51.49; 22 páginas; 93 imágenes referenciadas presentes; 345 hojas CSS separadas; cabecera `uma-header-b`. |
| Captura pública | Comprobada | Sin secciones de respaldo utilizadas, sin hojas faltantes y sin URL externas de red en CSS. |
| Instalador NSIS x64 | Generado, instalado y ejecutado | Instalación `/S` en un directorio nuevo: `exitCode: 0`, `executableFound: true`; aplicación instalada aprobó el ensayo offline. |
| Instalación offline en Windows 11 limpio | Pendiente | Requiere un equipo o máquina virtual Windows 11 con la red físicamente desconectada y sin herramientas de desarrollo. |
| Puente instalado en el sitio | Instalado y activo; estado HTTP 200 | WordPress confirmó la activación de UMA Windows Bridge 0.1.0; la ruta pública declara complemento offline, publicador y tabla de avisos disponibles. |
| Integración con una cuenta real | Pendiente | Falta completar la autorización, publicar desde el ejecutable y recuperar los avisos del usuario. |
| Firma y actualizaciones automáticas | Pendiente | Sin certificado/editor configurado ni canal de distribución operativo. |

Los registros de la ejecución de Windows se conservan en el artefacto `UMA-Windows-0.1.0-x64`, identificador `15831329390`. Los tres resultados JSON del ensayo Electron indican `passed: true`. El resultado de instalación indica `exitCode: 0` y `executableFound: true`. Los archivos descargados se verificaron contra los hashes SHA-256 de la compilación; sus valores se recogen al final de este documento.

### Ejecución nativa registrada

| Etapa | Resultado observado |
| --- | --- |
| Suite JavaScript | 35 pruebas ejecutadas y aprobadas: 16 de persistencia, 12 de sincronización y 7 de seguridad. |
| Electron en desarrollo | Ensayo aprobado con interfaz local, SQLite y reapertura de la clave DPAPI real. |
| Aplicación `win-unpacked` | Ensayo aprobado contra el ejecutable empaquetado, incluida la reapertura de la clave DPAPI real. |
| Instalación NSIS | Instalación silenciosa `/S` en un directorio nuevo; salida 0 y ejecutable encontrado. |
| Aplicación instalada | Arranque offline en modo de ensayo aprobado; reapertura de SQLite y de la clave DPAPI real. |

La ejecución aprobada incluye la corrección de escritura atómica que abre el descriptor con permiso de escritura antes de `fsync`. El resultado anterior que falló en ese punto no se utiliza como evidencia de aceptación.

### Límites del ensayo de arranque

El comando `npm run test:smoke` utiliza un directorio de datos temporal y un cliente configurado como desconectado. Comprueba la carga de la interfaz local, el puente interno, la ausencia de acceso a Node desde la interfaz y la conservación de un borrador después de reabrir SQLite. En Windows protege y vuelve a abrir la clave con DPAPI real. En Linux utiliza una clave de prueba aleatoria y ese ensayo no verifica DPAPI.

El workflow comprobó además el instalador NSIS y ejecutó el ensayo contra la aplicación empaquetada y la instalada. La desconexión del cliente se simula: no se cortó físicamente la red del equipo. No se reinició el sistema operativo ni se probaron Windows 11, la autorización contra el sitio real, las notificaciones del sistema o una actualización firmada. La reapertura de SQLite y DPAPI acredita persistencia en el perfil del runner Windows Server utilizado.

## Comprobaciones realizadas en el código local

- [x] Guardar un borrador incompleto de invitado y recuperarlo después de reabrir la base de datos.
- [x] Conservar los adjuntos y su asociación al borrador.
- [x] Impedir lecturas y modificaciones de borradores de otra cuenta.
- [x] Asociar un borrador de invitado únicamente mediante una acción explícita.
- [x] Validar campos obligatorios, consentimiento e imagen antes de encolar.
- [x] Mantener inmutable el contenido encolado.
- [x] Conservar el mismo UUID y los intentos después de un envío interrumpido.
- [x] Respetar la espera de reintento y conservar el trabajo cuando la sesión requiere renovación.
- [x] Exigir un recibo válido para marcar un envío como recibido, conservando su estado real de moderación.
- [x] Evitar que un envío confirmado vuelva a enviarse con el mismo identificador.
- [x] Conservar contenido y motivo de un rechazo para una corrección explícita en un nuevo borrador.
- [x] Sustituir el catálogo de forma atómica, diferenciando los idiomas.
- [x] Mantener las lecturas de notificaciones frente a una respuesta anterior del servidor.
- [x] Proteger datos privados mediante el codec de cifrado y rechazar una clave incorrecta.
- [x] Validar ubicación, tamaño y límites de los adjuntos, incluidos archivos cifrados.
- [x] Rechazar una base de datos de una versión más nueva sin sustituir su contenido.

## Comprobaciones pendientes en Windows 11 x64

Estas acciones requieren observación en un equipo Windows 11 x64 y resultados conservados. Las pruebas automatizadas aprobadas en Windows Server 2025 no se trasladan automáticamente a esta lista de aceptación manual.

| Prueba | Procedimiento | Criterio de aceptación | Estado |
| --- | --- | --- | --- |
| Instalador completo | Copiar el `.exe` a un Windows limpio sin conexión e instalar. | No descarga componentes durante la instalación y crea los accesos configurados. | Pendiente |
| Primera apertura offline | Abrir tras instalar, manteniendo la red desconectada. | Interfaz, logo, cabecera, navegación y páginas incluidas disponibles. | Pendiente |
| Diseño | Revisar ventana normal, maximizada y estrecha; recorrer páginas. | Cabecera, barra roja, acciones, tarjetas y navegación legibles, sin solapamientos que impidan el uso. | Pendiente |
| Borrador y fotografía | Crear como invitado, añadir una imagen, cerrar y reiniciar Windows. | Mismos campos, archivo y UUID recuperables después del reinicio. | Pendiente |
| Protección real en Windows 11 | Guardar datos con el usuario de Windows y reabrir normalmente. | Clave desbloqueada mediante DPAPI; ausencia de fallback de datos privados en texto claro. | Pendiente en Windows 11; DPAPI aprobado en Windows Server 2025 |
| Cuenta | Con el puente operativo, aprobar el código en el navegador. | La aplicación identifica la cuenta aprobada y conserva su sesión protegida. | Pendiente |
| Separación de cuentas | Usar dos cuentas de ensayo y alternar entre ellas. | Ninguna muestra ni envía los borradores privados de la otra. | Pendiente |
| Envío con fotografía | Preparar sin conexión, autorizar envío y reconectar. | WordPress crea una única publicación o devuelve un rechazo claro; se conserva el recibo. | Pendiente |
| Respuesta perdida | Interrumpir la conexión durante un envío de ensayo y reintentar. | Se consulta el recibo con el mismo UUID; no se crean duplicados. | Pendiente |
| Sesión caducada | Revocar la sesión y solicitar envío. | Se conserva el trabajo y se solicita autorización nueva. | Pendiente |
| Notificación nativa | Generar un evento de ensayo del usuario con la ventana abierta y en bandeja. | Windows muestra el aviso permitido; el historial local no lo duplica. | Pendiente |
| Salida completa | Salir, generar un aviso de ensayo y volver a abrir con conexión. | La recepción se reanuda al iniciar; no se promete entrega mientras el proceso está detenido. | Pendiente |
| Limpieza de descargas | Limpiar imágenes temporales con borradores pendientes. | Los adjuntos y campos de los borradores se conservan. | Pendiente |
| Actualización manual | Instalar una segunda versión sobre la primera. | Conserva configuración, catálogo, borradores y cola; aplica correctamente las migraciones. | Pendiente |
| Actualización firmada | Configurar canal y firma, descargar una actualización de ensayo. | Verifica procedencia/firma y aplica la actualización conservando datos. | Pendiente |
| Desinstalación | Desinstalar tras guardar borradores de ensayo. | Comportamiento de conservación de datos coincide con lo documentado. | Pendiente |

## Comprobaciones en WordPress

La guía de instalación y el contrato están en [wordpress/README.md](../wordpress/README.md). El 4 de diciembre de 2026 se instaló y activó UMA Windows Bridge 0.1.0. La administración de WordPress mostró **Plugin activado** y la acción **Desactivar**. Después, [la ruta de estado del puente](https://unmillondeanuncios.online/wp-json/uma-windows/v1/status) respondió HTTP 200 con estos valores:

| Campo | Valor observado |
| --- | --- |
| `version` | `0.1.0` |
| `authentication` | `device-authorization` |
| `submission_protocol` | `2` |
| `offline_plugin_available` | `true` |
| `publisher_available` | `true` |
| `notices_available` | `true` |
| `max_file_bytes` | `2147483648` |
| `max_total_bytes` | `104857600` |
| `max_files` | `12` |

Estos valores acreditan la disponibilidad declarada por el puente y su tabla de avisos. La comprobación integrada con una cuenta real y el ejecutable sigue pendiente. El límite del cliente permanece en 64 MiB por archivo y 100 MiB en conjunto.

También se comprobó el protocolo anónimo en el sitio real: `account`, `notices` y la consulta de recibo sin credenciales devolvieron HTTP 401 (`unauthorized`). `auth/start` respondió HTTP 200 con secreto de dispositivo de 32 bytes, código de usuario, caducidad de 600 segundos y sondeo cada 5 segundos. `auth/poll` respondió `pending`, sin entregar un token antes de aprobar la cuenta. Las respuestas comprobadas incluyen `Cache-Control: private, no-store, max-age=0`. No se aprobó una cuenta ni se creó un anuncio con estas comprobaciones.

- [x] Instalar y activar UMA Windows Bridge 0.1.0 en el sitio de destino.
- [x] Consultar la ruta pública de estado mediante HTTPS y obtener HTTP 200.
- [x] Confirmar que el puente declara disponibles el complemento offline compatible con protocolo 2 y `/mv-news/v1/publish` del tema activo.
- [x] Consultar `/wp-json/uma-windows/v1/status` y registrar disponibilidad de la tabla de avisos y límites de subida.
- [ ] Comprobar el paso de la cabecera `Authorization` hasta PHP con una sesión real.
- [ ] Completar autorización desde navegador con una cuenta suscriptora de ensayo y verificar rechazo/revocación.
- [ ] Probar una subida multipart real y confirmar que el tema aplica sus cuotas, permisos y moderación.
- [ ] Probar consulta de recibo, reintento, rechazo y conflicto de contenido con el mismo UUID.
- [ ] Comprobar la separación de usuarios y el restablecimiento de permisos tras cada petición.
- [ ] Registrar un cambio real del estado de un anuncio y recuperar el aviso y su lectura desde Windows.
- [ ] Verificar las tareas de mantenimiento y la retención de 180 días del historial del puente.

Las 33 aserciones PHP aisladas y la respuesta pública de estado no sustituyen las pruebas pendientes con una cuenta real contra WordPress, su base de datos, el tema y el alojamiento.

## Condiciones y límites conocidos

**Recepción no confirmada.** Un fallo dentro del publicador puede dejar el recibo en `processing`. El cliente conserva el UUID y el trabajo y vuelve a consultar. Si el servidor no resuelve el recibo, hace falta revisión en WordPress; no se crea automáticamente otra operación para duplicar el anuncio.

**Datos incluidos y descargados.** La primera instalación dispone de la copia pública española empaquetada. El catálogo consultable mediante el buscador se obtiene del servidor y la información privada requiere una autorización previa. La traducción completa de las páginas no se declara terminada.

**Cuentas y reglas.** La validación final de cuotas, permisos, precios, contratación y moderación pertenece al servidor. Conservar información offline no permite confirmar nuevas condiciones del servicio.

**Notificaciones.** Se implementan avisos locales y consultas al historial del usuario mientras el proceso está ejecutándose o en bandeja. No hay FCM nativo para Windows, recepción con el proceso cerrado o el equipo apagado, integración de pagos ni bandeja administrativa global. Las notificaciones de sistema siguen pendientes de verificación nativa.

**Actualizaciones y distribución.** El código está preparado, pero faltan firma y política de distribución configuradas, además de su comprobación integral. No hay publicación en una tienda. El destino portátil no se considera verificado.

## Registro de ejecución y artefactos verificados

| Evidencia | Valor |
| --- | --- |
| Commit comprobado | `d9779457d613b323498a2f74ca77f1906d628910` |
| Ejecución del workflow | [UMA Windows Offline, ejecución 47318579707](https://github.com/santiagoncogo/un-millon-de-anuncios-online/actions/runs/47318579707) |
| Artefacto | `UMA-Windows-0.1.0-x64`; identificador `15831329390` |
| Versión exacta de Windows | Windows Server 2025 Datacenter 10.0.26100 |
| Resultado de las pruebas en Windows | 35 de 35 aprobadas |
| Resultado de los ensayos Electron | Desarrollo, `win-unpacked` e instalada: `passed: true` en los tres |
| Instalación | NSIS `/S`, directorio nuevo; `exitCode: 0`, `executableFound: true` |
| Protección de clave | `keyProtection: "windows-dpapi"`, `protectedKeyReopened: true` en los tres ensayos |
| Instalador generado y tamaño | `UMA-Windows-Setup-x64-0.1.0.exe`; 128196049 bytes, 122,26 MiB, 128,20 MB |
| Complemento ZIP y tamaño | `UMA-Windows-Bridge-0.1.0.zip`; 11591 bytes |
| Estado de firma | Sin firma de producción configurada |
| Instalación en Windows 11 limpio sin red física | Pendiente |
| Despliegue del puente | UMA Windows Bridge 0.1.0 instalado y activo; consulta de estado HTTP 200 |
| Dependencias y tabla de avisos | `offline_plugin_available`, `publisher_available` y `notices_available`: `true` |
| Prueba integrada con cuenta real | Pendientes autorización, publicación desde el ejecutable y recuperación de avisos |

SHA-256 del instalador, verificado después de descargarlo y contrastado con el registro de la compilación:

```text
60fc3c0bbdc57aa53146767b9489cb37d05a0421969ae2618b4d398a9040bfd4
```

SHA-256 calculado para `UMA-Windows-Bridge-0.1.0.zip`, extraído del artefacto cuya huella completa se contrastó con GitHub Actions:

```text
79b83b03b38ccd49e70b72921c0aa673a2e75a3d0d037bff8f6e11a7c723fbc4
```

Las futuras actualizaciones de este registro deben incorporar únicamente resultados observados, con su ejecución, registros y hash del binario correspondiente. Los hashes identifican los archivos entregados; no sustituyen la firma digital de producción.
