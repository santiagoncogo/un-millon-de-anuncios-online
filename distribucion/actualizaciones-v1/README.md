# Candidato de actualización UMA (177)

**No desplegar todavía.** Este módulo adicional no altera el tema activo ni su HTML, la publicación Alpha, el AAB, las cuentas ni el catálogo existente. Base de revisión: `uma2027/pruebas-177-20270101`, 2.0.34/177.

## Estado constatado

- El cliente Flutter ya comprueba al iniciar, reconectar, regresar a primer plano, cada ~15 minutos y manualmente desde ajustes. Conserva «Más tarde» y canal de Play Core.
- El catálogo `distribucion/descargas.json` contiene cero paquetes. `distribucion/firmantes.json` contiene el certificado Android público existente y ningún firmante Windows autorizado.
- El verificador y página de esta carpeta añaden firma de manifiesto Ed25519, política, vencimiento, secuencia antirretroceso, HTTPS, URL exacta UMA, comprobación de identificador/certificado para Android y huella aprobada de Authenticode para Windows. La página responde al inicio, recuperación de red, vuelta a primer plano y comprobación manual. «Más tarde» conserva 24 h; una verificación manual vuelve a mostrar la oferta.
- Sin clave pública de producción y feed habilitado, no se ofrece ningún paquete directo. No hay enlace APK/EXE simulado. Google Play conserva el enlace de Play y nunca usa el catálogo directo.
- La página solamente enlaza un instalador **aprobado por el catálogo y manifiesto firmado**; no lo instala ni ejecuta. El instalador Android/Windows deberá validar bytes y firma realmente antes de ejecutar. Windows debe verificar Authenticode (editor + huella); el catálogo vacío permanece bloqueado.
- El paquete Android independiente de desarrollo tiene otro identificador. No migrar ni cruzar canales.

## Contrato de servidor y firma, pendiente de conexión

Servir por HTTPS de mismo origen (ruta candidata `/wp-json/uma-centro/v1/actualizaciones/android` y `.../windows`). No registrar identificadores de usuarios. Usar como entrada el catálogo público que `distribucion/catalogo.py` ya valida y coteja con Releases reales, no un enlace introducido arbitrariamente. Publicar un manifiesto firmado solo después de confirmar artefacto, tamaño, SHA-256, versión, package ID/certificado o firma Windows y publicación. Sin archivo admitido: `state: unavailable`; jamás inventar hash o descarga. Retirar con una secuencia creciente y `withdrawn`.

Firmar los bytes UTF-8 exactos de un JSON de esta forma: envelope `{schema:1,payload:<base64>,signature:<base64 firma Ed25519 de 64 bytes>}`. El payload es `{schema:1, appId:"uma-public", platform:"android"|"windows", channel:"directa"|"windows", version, build, minSupportedBuild, sequence, state, policy, criticalReason (si crítico), notes:[], issuedAt, expiresAt, method, downloadUrl, sizeBytes, sha256, packageId (Android), certificateSHA256}`. Método Android `android-direct`, Windows `windows-signed`. Fechas UTC ISO, expiración máxima 90 días. Firmar desligadamente con una clave nueva de manifiesto independiente de la firma del APK. Nunca publicar la privada. La clave pública se distribuye como dato fijo de código, no desde el propio manifiesto. No se crean claves de producción ni endpoints reales aquí.

## Integración nativa pendiente

En `uma-native/lib/releases168.dart` conservar todas las ramas iniciales de `refresh`: la app independiente retorna, Play utiliza `UmaPlayUpdate`, y web utiliza exclusivamente su `version.json` del tema desplegado. Sustituir únicamente la lectura y conversión de catálogos directos Android/Windows por una verificación de la misma firma Ed25519 (dependencia Flutter auditada como `cryptography`, pruebas Flutter en el repositorio estándar) y usar secuencia guardada por plataforma/canal y certificado aceptado. No convertir la oferta en `UmaRelease` hasta validar todas las propiedades; si falla firma, fuente, vigencia o secuencia, anular item y transferencia mediante `_match(null)`, sin recurrir al feed no firmado. Conservar `compatibleInstaller172`, `installerDigest172`, `_isNewer169`, los límites de tamaño, la UI multilingüe, las pruebas existentes y el botón «Más tarde». Verificar la versión remota de nuevo inmediatamente antes de habilitar la descarga. APK realmente firmado: usar el inspector nativo antes de abrir; en Windows validar Authenticode con WinVerifyTrust y pin; prohibir ejecución automática. No usar las claves de fixture de las pruebas.

Se requiere Flutter/Dart y los dos equipos para validar, compilar y verificar una instalación in-place; esta carpeta no afirma haber realizado esas pruebas. Mantener la firma del APK y la distribución Alpha originales.

## Pruebas reproducibles (sin red ni coste)

`node --test test.cjs` — clave efímera en memoria, no se guarda en disco; pruebas positivas y negativas. `node --check page.js` y `node --check uma-update.js`.
