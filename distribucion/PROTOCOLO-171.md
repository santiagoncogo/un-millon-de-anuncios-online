# Publicación de UMA y UMA Studio

Antes de cambiar archivos, identificar si afecta a contenido, servidor, web, Android o Windows y cuál de las dos aplicaciones lo necesita. Partir de la última fuente verificada. Respaldar el estado activo y registrar versión, código, fecha, tamaño, SHA-256 y certificado público cuando exista. Conservar los originales y los datos de las cuentas.

## Destinos

| Cambio | Comprobaciones | Resultado |
| --- | --- | --- |
| Contenido | Permisos, revisión, idioma, sincronización | WordPress o catálogo. No requiere binarios |
| Tema y PWA | Regresión, rutas de instalación, recursos versionados, formularios abiertos, caché selectiva y seis idiomas | ZIP privado del tema, prueba de salud y versión visible |
| Cliente público | Flutter, paquete, certificado, versión anterior, canal, bandeja, compatibilidad | APK firmado para descarga directa y AAB privado solo para Play, o EXE con Authenticode válido |
| Studio | Identidad de equipo, permisos, suspensión, lector autenticado, emisor propio, versiones compatibles | Instaladores privados y Bridge verificado |
| Distribución | Revisión de accesibilidad del archivo, tamaño, digest y certificado | Actualizar el catálogo de la plataforma correspondiente |

## Reglas de activación

1. Comprobar la pista en Play Console y el mayor código utilizado antes de compilar. Mantener asistentes, testers, territorios y canal. Verificar que el nuevo número supere también los candidatos ya compilados.
2. Ejecutar el flujo de pruebas. No publicar artefactos de trabajo que carezcan de firma. Los archivos de firma se conservan en privado. El paquete de UMA es com.unmillondeanuncios.app y el de Studio es online.uma.studio.
3. Firmar y verificar en el entorno privado. Una instalación de Play usa exclusivamente Play Core o la tienda. La firma de subida y la distribuida por Play son diferentes según la comprobación de la versión 169. Nunca pedir que se desinstale para saltar de canal.
4. Usar un lanzamiento estable de UMA con etiqueta vX.Y.Z, activos históricos UMA-X.Y.Z-Android.apk o UMA-X.Y.Z-Setup-x64.exe y, si se incluyen, alias idénticos Un-Millon-de-Anuncios-Android.apk y Un-Millon-de-Anuncios-Windows.exe. El catálogo usa siempre la URL con etiqueta y la huella del activo histórico. Nunca deducir la plataforma con una búsqueda de la última Release global. No alojar Studio ni AAB en este repositorio.
5. Comparar bytes, ruta, identificador, firma y hash. Ejecutar catalogo.py y comprobar el archivo descargado. Solo después actualizar distribucion/descargas.json en la rama de catálogo que lee Centro168. Confirmar en el servidor las rutas de descargas y versiones. Comprobar las tarjetas de Descargas con una sesión pública y otra de equipo. Las URL introducidas por el visitante no autorizan nada.
6. En Play, registrar por separado la aceptación del AAB, la revisión y la disponibilidad para la pista. Enviar una única comunicación por destinatario, aplicación, canal, evento y versión cuando exista disponibilidad confirmada y autorización. Consultar las bajas. Un envío aceptado por el proveedor no demuestra recepción.
7. Retirar únicamente la entrada afectada y restaurar la configuración anterior si hay fallos. Nunca bajar el código Android. Para corregir un lanzamiento, emitir un número superior.
