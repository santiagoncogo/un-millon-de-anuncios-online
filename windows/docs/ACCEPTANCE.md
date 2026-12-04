# Registro de aceptación — Windows 0.1.0

**Fecha de referencia: 4 de diciembre de 2026 · zona horaria: Africa/Malabo.**

Este documento distingue implementación, pruebas aisladas y verificación real en el sistema de destino. Debe actualizarse con el enlace de la ejecución y sus resultados cuando termine la compilación y comprobación de Windows.

## Estado comprobado

| Área | Resultado registrado | Alcance de la evidencia |
| --- | --- | --- |
| TypeScript | Correcto | Compilación del código de la aplicación. |
| Persistencia | 16 pruebas superadas | SQLite, reinicio, cuentas, cifrado inyectado, borradores de invitado, cola, límites de archivos y recibos. |
| Sincronización | 12 pruebas superadas | Casos controlados del motor con respuestas simuladas; no son publicaciones realizadas en producción. |
| Seguridad del cliente | 7 pruebas superadas | Validaciones cubiertas por la suite; no equivale a una auditoría integral del producto. |
| Puente WordPress | 33 aserciones aisladas correctas | Código PHP real y protocolo Android dentro de un entorno de prueba con funciones de WordPress y publicador controlados. |
| Arranque real de Electron | Superado en Linux | Electron 45.6.1, Node 24.23.0; interfaz, navegación y persistencia en el modo de ensayo. |
| Recursos iniciales | Comprobados | Tema 23.51.49; 22 páginas; 93 imágenes referenciadas presentes; 345 hojas CSS separadas; cabecera `uma-header-b`. |
| Captura pública | Comprobada | Sin secciones de respaldo utilizadas, sin hojas faltantes y sin URL externas de red en CSS. |
| Compilación y ejecución nativa Windows | Pendiente de registrar | El workflow y la configuración existen; falta acreditar aquí el resultado final. |
| Instalación offline en Windows limpio | Pendiente | Requiere un equipo o máquina virtual Windows sin conexión y sin herramientas de desarrollo. |
| Puente instalado en el sitio | Pendiente | El código y la guía están disponibles; todavía no se ha desplegado mediante este trabajo. |
| Firma y actualizaciones automáticas | Pendiente | Sin certificado/editor configurado ni canal de distribución operativo. |

Los resultados del ensayo Electron se escriben en `windows/test-results/smoke-result.json`, `smoke.log` y `windows-offline-startup.png`. El resultado revisado identifica `platform: linux` y `packaged: false`. La línea `UMA_SMOKE_OK` acredita el modo de ensayo utilizado, no una instalación Windows.

### Límites del ensayo de arranque

El comando `npm run test:smoke` utiliza un directorio de datos temporal, una clave de prueba y un cliente configurado como desconectado. Comprueba la carga de la interfaz local, el puente interno, la ausencia de acceso a Node desde la interfaz y la conservación de un borrador después de reabrir SQLite.

No comprueba el instalador NSIS, la ausencia física de red en un equipo Windows, DPAPI real, una autorización de usuario, las notificaciones del sistema ni una actualización firmada. El workflow añade un segundo ensayo contra el ejecutable empaquetado; su resultado debe registrarse aparte cuando exista.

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

Estas acciones requieren observación en Windows y resultados conservados. No se marcan como superadas por el hecho de que el código correspondiente exista.

| Prueba | Procedimiento | Criterio de aceptación | Estado |
| --- | --- | --- | --- |
| Instalador completo | Copiar el `.exe` a un Windows limpio sin conexión e instalar. | No descarga componentes durante la instalación y crea los accesos configurados. | Pendiente |
| Primera apertura offline | Abrir tras instalar, manteniendo la red desconectada. | Interfaz, logo, cabecera, navegación y páginas incluidas disponibles. | Pendiente |
| Diseño | Revisar ventana normal, maximizada y estrecha; recorrer páginas. | Cabecera, barra roja, acciones, tarjetas y navegación legibles, sin solapamientos que impidan el uso. | Pendiente |
| Borrador y fotografía | Crear como invitado, añadir una imagen, cerrar y reiniciar Windows. | Mismos campos, archivo y UUID recuperables después del reinicio. | Pendiente |
| Protección real | Guardar datos con el usuario de Windows y reabrir normalmente. | Clave desbloqueada mediante DPAPI; ausencia de fallback de datos privados en texto claro. | Pendiente |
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

## Comprobaciones pendientes en WordPress

La guía de instalación y el contrato están en [wordpress/README.md](../wordpress/README.md).

- [ ] Activar UMA Windows Bridge 0.1.0 en el sitio de destino.
- [ ] Comprobar HTTPS y la cabecera `Authorization` hasta PHP.
- [ ] Confirmar `uma-android-offline` 1.0.7 o protocolo compatible y `/mv-news/v1/publish` del tema activo.
- [ ] Consultar `/wp-json/uma-windows/v1/status` y verificar dependencias, tabla de avisos y límites de subida.
- [ ] Completar autorización desde navegador con una cuenta suscriptora de ensayo y verificar rechazo/revocación.
- [ ] Probar una subida multipart real y confirmar que el tema aplica sus cuotas, permisos y moderación.
- [ ] Probar consulta de recibo, reintento, rechazo y conflicto de contenido con el mismo UUID.
- [ ] Comprobar la separación de usuarios y el restablecimiento de permisos tras cada petición.
- [ ] Registrar un cambio real del estado de un anuncio y recuperar el aviso y su lectura desde Windows.
- [ ] Verificar las tareas de mantenimiento y la retención de 180 días del historial del puente.

Las 33 aserciones PHP aisladas no sustituyen estas pruebas contra WordPress, su base de datos, el tema y el alojamiento real.

## Condiciones y límites conocidos

**Recepción no confirmada.** Un fallo dentro del publicador puede dejar el recibo en `processing`. El cliente conserva el UUID y el trabajo y vuelve a consultar. Si el servidor no resuelve el recibo, hace falta revisión en WordPress; no se crea automáticamente otra operación para duplicar el anuncio.

**Datos incluidos y descargados.** La primera instalación dispone de la copia pública española empaquetada. El catálogo consultable mediante el buscador se obtiene del servidor y la información privada requiere una autorización previa. La traducción completa de las páginas no se declara terminada.

**Cuentas y reglas.** La validación final de cuotas, permisos, precios, contratación y moderación pertenece al servidor. Conservar información offline no permite confirmar nuevas condiciones del servicio.

**Notificaciones.** Se implementan avisos locales y consultas al historial del usuario mientras el proceso está ejecutándose o en bandeja. No hay FCM nativo para Windows, recepción con el proceso cerrado o el equipo apagado, integración de pagos ni bandeja administrativa global. Las notificaciones de sistema siguen pendientes de verificación nativa.

**Actualizaciones y distribución.** El código está preparado, pero faltan firma y política de distribución configuradas, además de su comprobación integral. No hay publicación en una tienda. El destino portátil no se considera verificado.

## Registro para completar tras la ejecución Windows

| Evidencia | Valor |
| --- | --- |
| Commit comprobado | Pendiente de registrar |
| Ejecución del workflow | Pendiente de registrar |
| Versión exacta de Windows | Pendiente de registrar |
| Resultado de las pruebas en Windows | Pendiente de registrar |
| Resultado del ejecutable empaquetado | Pendiente de registrar |
| Instalador generado y tamaño | Pendiente de registrar |
| SHA-256 del instalador | Pendiente de registrar |
| Estado de firma | Sin firma de producción configurada |
| Instalación offline en equipo limpio | Pendiente de registrar |
| Despliegue y prueba del puente | Pendiente de registrar |

Actualizar únicamente con resultados observados, adjuntando los registros del workflow, capturas pertinentes y el hash del binario probado.
