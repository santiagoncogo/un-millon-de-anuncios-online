# Registro de cambios

## 0.1.0 — 4 de diciembre de 2026

Primera versión de Un Millón de Anuncios destinada a Windows 11 x64. Instalador generado y comprobado en Windows Server 2025 Datacenter 10.0.26100. La aceptación en un equipo Windows 11 limpio y físicamente desconectado sigue pendiente.

### Incorporado

- Aplicación Electron 45.6.1 con interfaz local y arranque independiente de la respuesta del servidor.
- Recursos públicos del tema 23.51.49: 22 páginas, 93 imágenes referenciadas y cabecera original completa.
- Conservación de 345 hojas CSS independientes para mantener el orden y el aislamiento de los estilos de la web.
- Navegación local, catálogo descargado, búsqueda, filtros y favoritos locales.
- SQLite con persistencia entre aperturas, separación de cuentas y control de versiones del esquema.
- Borradores de invitado, guardado automático, archivos adjuntos y asignación explícita a una cuenta después del inicio de sesión.
- Cifrado AES-256-GCM de datos privados y adjuntos, con clave protegida mediante el almacén seguro de Windows y DPAPI en la ejecución normal.
- Cola de envío con UUID persistente, contenido inmutable después de encolar, reintentos y consulta de recibos antes de publicar.
- Conservación del trabajo ante sesión caducada, interrupción, rechazo o resultado pendiente de confirmación.
- UMA Windows Bridge 0.1.0: autorización desde el navegador habitual, tokens por cuenta, delegación al publicador existente, recibos y avisos del usuario.
- Centro de notificaciones, estado leído, consultas periódicas al puente y opción de ejecución en la bandeja del sistema.
- Ajustes de idioma, tema, descargas, espacio, notificaciones e inicio con Windows.
- Instalador NSIS completo para Windows x64, destino portátil opcional y workflow de compilación Windows con artefactos y hashes.
- Preparación del código de actualización; canal automático condicionado a configuración y firma.

### Corregido

- Escritura atómica de datos en Windows: `fsync` utiliza un descriptor con permiso de escritura. La corrección permite completar la instalación y recuperar los datos protegidos en los ensayos nativos.

### Verificado durante el desarrollo

- 35 de 35 pruebas JavaScript aprobadas también en Windows: 16 de persistencia, 12 de sincronización y 7 de seguridad.
- 33 aserciones PHP aisladas del puente y su delegación al protocolo Android.
- Compilación TypeScript sin errores.
- Arranque real de Electron 45.6.1 en Linux, con Node 24.23.0, interfaz local y persistencia del borrador al reabrir SQLite. Ese ensayo simula la desconexión y utiliza una clave aleatoria de prueba.
- Tres ensayos aprobados en Windows Server 2025 Datacenter 10.0.26100: desarrollo, `win-unpacked` y ejecutable instalado. Los tres registran `passed: true`, `keyProtection: "windows-dpapi"` y `protectedKeyReopened: true`.
- Instalación NSIS `/S` en un directorio nuevo con `exitCode: 0` y `executableFound: true`; apertura offline en modo de ensayo y reapertura de SQLite y de la clave DPAPI real desde la aplicación instalada.
- Instalador `UMA-Windows-Setup-x64-0.1.0.exe` de 128196049 bytes y complemento ZIP de 11591 bytes descargados. Huellas del artefacto completo y del instalador contrastadas con la compilación; huella individual del complemento calculada tras extraerlo.
- UMA Windows Bridge 0.1.0 instalado y activado en WordPress. La administración confirmó la activación y la ruta pública de estado respondió HTTP 200 con autorización `device-authorization`, protocolo 2, complemento offline y publicador disponibles y tabla de avisos disponible.
- Protocolo anónimo comprobado en el sitio: rutas privadas rechazan solicitudes sin credenciales con HTTP 401; inicio de autorización correcto y sondeo `pending` sin token hasta aprobar la cuenta; cabeceras de respuesta privadas y sin caché.
- Límites declarados por el puente activo: 2147483648 bytes por archivo, 104857600 bytes en conjunto y 12 archivos. La aplicación conserva su límite individual de 64 MiB.
- Recursos locales sin hojas faltantes ni URL externas de red en CSS.

La [ejecución aprobada](https://github.com/santiagoncogo/un-millon-de-anuncios-online/actions/runs/47318579707) probó el commit `d9779457d613b323498a2f74ca77f1906d628910` y produjo el artefacto `15831329390`. El detalle, los hashes y los límites de estas comprobaciones están en [docs/ACCEPTANCE.md](docs/ACCEPTANCE.md).

### Pendiente de verificar o conectar

- Instalación en Windows 11 limpio con la red físicamente desconectada, recuperación tras reiniciar el sistema operativo, notificaciones nativas y actualización conservando datos.
- Autorización de una cuenta real, publicación integrada desde el ejecutable y recuperación de avisos con el puente activo, el tema y el alojamiento de destino.
- Firma digital y canal de actualizaciones.
- Sincronización de favoritos con la web y revisión completa de traducciones.
- Distribución en una tienda.

Los avisos remotos utilizan consultas mientras el proceso está abierto o en la bandeja. FCM nativo para Windows, recepción con el proceso cerrado o el equipo apagado, pagos y avisos administrativos globales quedan fuera de esta primera implementación.
