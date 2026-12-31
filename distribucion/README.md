# Distribución directa de UMA

`descargas.json` contiene una entrada como máximo por plataforma. Empieza vacío. El archivo independiente `firmantes.json` admite únicamente huellas SHA-256 públicas de certificados de UMA en hexadecimal minúsculo. Las listas vacías impiden altas. Confirmar cada huella por un canal independiente con el responsable de firma antes de cambiar las listas. Conviene revisar estos cambios por separado y proteger la rama de distribución.

Este directorio no almacena claves privadas, certificados con clave, credenciales ni contraseñas. No ejecuta instaladores, no envía avisos y no escribe en GitHub. El catálogo público se prepara después de validar el instalador firmado y de que la publicación de GitHub exista. El orden evita anunciar una versión que todavía no puede descargarse.

## Comprobaciones sin red

Con Python 3.10 o posterior, desde la raíz del repositorio, ejecutar lo siguiente.

```sh
python3 -B distribucion/catalogo.py validar
python3 -B -m unittest discover -s distribucion -p 'test_*.py'
```

La primera orden verifica el formato y la lista local de confianza. Una lista vacía es válida y significa que no se ofrece una descarga. Las pruebas usan archivos ficticios y simulan las herramientas de firma. No demuestran la validez de un certificado ni la instalación en equipos físicos.

## Incorporar una versión

1. Revisar el mayor código y versión ya distribuidos para esa plataforma, incluidas las retiradas y las distintas pistas de la aplicación Android. Los dos valores anteriores son obligatorios en la orden. El script no tiene acceso a Play Console. Los límites históricos mínimos para una nueva alta son posteriores a Windows 2.0.20 y a Android 2.0.24 con código superior a 167. El código es independiente de la versión semántica.
2. Verificar localmente un candidato de UMA firmado con las herramientas oficiales ya disponibles. En Android se exige `apksigner` y `aapt2` o `aapt`, paquete `com.unmillondeanuncios.app`, un único firmante autorizado y coincidencia de nombre y código de versión. En Windows se exige PowerShell con Authenticode válido, certificado autorizado, `ProductName` igual a `Un Millón de Anuncios` y `ProductVersion` coincidente. Las altas se rechazan si faltan estas herramientas o falla la comprobación. Windows puede aplicar las comprobaciones de confianza de certificados de su sistema operativo. El código de distribución de Windows se controla en el catálogo.
3. Una vez que el responsable haya publicado el archivo en GitHub Releases del repositorio de UMA, usar la etiqueta exacta `vX.Y.Z`. El archivo debe llamarse `UMA-X.Y.Z-Android.apk` o `UMA-X.Y.Z-Setup-x64.exe`. No se admite una versión preliminar. El proceso compara el nombre, el enlace canónico, la fecha UTC de publicación, el estado del activo, el tamaño en bytes y el digest SHA-256 comunicado por GitHub. Si la publicación también ofrece el alias `Un-Millon-de-Anuncios-Android.apk` o `Un-Millon-de-Anuncios-Windows.exe` de la plataforma revisada, se exige que aparezca una sola vez en esa misma etiqueta y coincidan el tamaño y la huella con el archivo histórico. Si falta una huella, se interrumpe el alta.
4. Preparar una simulación. El siguiente ejemplo usa datos ilustrativos. Sustituir las fechas, los números de versión y las rutas por los verificados.

```sh
python3 -B distribucion/catalogo.py incorporar android 2.0.25 /ruta/UMA-2.0.25-Android.apk --codigo 168 --ultima-version 2.0.24 --ultimo-codigo 167 --fecha 2026-12-31 --notas "Mejoras en la moderación" --respuesta-local /ruta/etiqueta.json
```

La opción `--respuesta-local` recibe una respuesta JSON guardada de la API de GitHub para la etiqueta, solo para simulación. Sustituirla por `--consultar-github` para hacer una lectura pública anónima por HTTPS. Añadir `--aplicar` únicamente al confirmar la simulación con la consulta pública. Así se reemplaza de forma atómica el catálogo local. La orden `validar --consultar-github` vuelve a cotejar los metadatos de cada entrada con su propia etiqueta. Ejecutar en una copia de trabajo de confianza sin otros procesos de edición concurrentes.

## Verificar una descarga antes de actualizar Centro UMA

Tras preparar el catálogo local, descargar el instalador desde la etiqueta correspondiente. Conservar el nombre original. Ejecutar la orden de su plataforma antes de publicar el catálogo. El primer ejemplo usa un nombre histórico ilustrativo y el segundo utiliza un alias.

```sh
python3 -B distribucion/catalogo.py comprobar android /ruta/UMA-2.0.25-Android.apk
python3 -B distribucion/catalogo.py comprobar windows "C:\Descargas\Un-Millon-de-Anuncios-Windows.exe"
```

`comprobar` consulta la oferta de esa plataforma en el catálogo local y acepta su nombre histórico o su alias. Contrasta el tamaño y la huella SHA-256 del archivo descargado. Sobre una copia temporal verifica la identidad de la aplicación, la versión y el firmante exacto con las mismas herramientas que el alta. En Windows se necesita Authenticode en un equipo Windows. El código de Android procede del manifiesto y el de Windows procede del catálogo.

Si falta la oferta o falla una comparación, la orden termina con error. Revisar esa descarga antes de anunciarla. El proceso no ejecuta el instalador, no modifica el catálogo y no consulta GitHub. Para comprobar el archivo histórico y el alias, descargar y verificar ambos por separado.

Los clientes que proceden de Google Play deben conservar su canal. Un APK firmado con una clave de subida puede ser incompatible con una instalación distribuida por Google Play. La descarga directa requiere además la verificación del instalador en el dispositivo antes de abrirlo.

## Retirada y recuperación

Para ocultar una oferta, indicar la plataforma y la versión exactas. Esta operación conserva el archivo y la etiqueta en GitHub Releases. Un enlace directo anterior puede seguir funcionando. Antes de volver a ofrecer una versión, comprobar la vigencia de su firma y revisar cuál fue la última versión distribuida.

```sh
python3 -B distribucion/catalogo.py retirar android 2.0.25
python3 -B distribucion/catalogo.py retencion /ruta/copias-web --activa 2.0.25
```

Ambas órdenes simulan sin modificar archivos salvo que se añada `--aplicar`. La segunda examina solo ZIP locales con nombre `UMA-X.Y.Z-Web.zip` e `index.html` en la raíz. Conserva la versión activa, sus dos predecesoras más recientes y todas las posteriores. Comprueba la integridad de las copias candidatas antes de mover las más antiguas a `.retiradas` en la misma carpeta. La cuarentena funciona en sistemas con enlaces físicos. No sobrescribe archivos y permite restaurarlos moviéndolos a su ubicación original. Si falta la activa o hay un ZIP candidato ilegible, se detiene. Ninguna orden elimina publicaciones remotas ni cambia el sitio.
