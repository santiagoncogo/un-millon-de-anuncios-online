# Registro de cambios

## 0.1.0 — 4 de diciembre de 2026

Primera implementación de Un Millón de Anuncios para Windows 11 x64. Estado: desarrollo y validación; instalación nativa de Windows pendiente de registrar.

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
- Preparación de instalador NSIS completo, destino portátil opcional y workflow de compilación Windows con artefactos y hashes.
- Preparación del código de actualización; canal automático condicionado a configuración y firma.

### Verificado durante el desarrollo

- 35 pruebas JavaScript: 16 de persistencia, 12 de sincronización y 7 de seguridad.
- 33 aserciones PHP aisladas del puente y su delegación al protocolo Android.
- Compilación TypeScript sin errores.
- Arranque real de Electron 45.6.1 en Linux, en modo de ensayo sin red, con Node 24.23.0, interfaz local y persistencia del borrador al reabrir SQLite.
- Recursos locales sin hojas faltantes ni URL externas de red en CSS.

El detalle y los límites de estas comprobaciones están en [docs/ACCEPTANCE.md](docs/ACCEPTANCE.md).

### Pendiente de verificar o conectar

- Generación y ejecución del instalador definitivo en Windows, instalación limpia sin internet, DPAPI real, notificaciones nativas y actualización conservando datos.
- Despliegue de UMA Windows Bridge en WordPress y comprobación con el tema activo y cuentas de ensayo.
- Firma digital y canal de actualizaciones.
- Sincronización de favoritos con la web y revisión completa de traducciones.
- Distribución en una tienda.

Los avisos remotos utilizan consultas mientras el proceso está abierto o en la bandeja. FCM nativo para Windows, recepción con el proceso cerrado o el equipo apagado, pagos y avisos administrativos globales quedan fuera de esta primera implementación.
