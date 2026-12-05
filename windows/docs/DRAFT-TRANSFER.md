# Borradores entre Android y Windows

Windows 0.3.0 importa y exporta **UMA-Draft ZIP, versión 1**, el formato de borradores utilizado por la aplicación Android 1.4.2 del proyecto. La transferencia se realiza mediante un archivo elegido por el usuario y funciona sin conexión.

## Uso

1. En Android, exporta el borrador como copia UMA-Draft y lleva el ZIP al equipo Windows.
2. En Windows, utiliza la acción de importar borrador. Comprueba el título, el número de archivos y la cuenta de destino antes de confirmar.
3. Se crea un borrador nuevo. Revisa todos los datos y vuelve a aceptar la responsabilidad del anuncio cuando quieras enviarlo.
4. Para el recorrido inverso, guarda una copia ZIP del borrador de Windows e impórtala en Android.

El ZIP exportado **no está cifrado**: contiene los textos y los archivos adjuntos del anuncio. Guárdalo en un lugar privado y compártelo sólo con su destinatario. Los originales dentro de la aplicación Windows siguen protegidos por el almacenamiento local cifrado.

La transferencia no inicia sesión, no publica anuncios ni añade el borrador a la cola de envío. Tampoco sustituye una copia de seguridad completa de la aplicación: no incluye la cuenta, el catálogo, los favoritos, los recordatorios ni las credenciales.

## Compatibilidad y límites

| Elemento | Comportamiento |
| --- | --- |
| Formato | `format: UMA-Draft`, `formatVersion: 1`; `draft.json` primero dentro del ZIP |
| Archivos | Hasta 12 por borrador; 25.000.000 bytes por archivo y 100.000.000 en total |
| ZIP completo | Hasta 101.000.000 bytes |
| Tipos comunes | JPEG, PNG, GIF, WebP, AVIF, MP4 y WebM |
| HEIC, HEIF, MOV y 3GP | Se rechazan explícitamente en esta versión Windows. Convierte los archivos antes de exportar; no se altera el original Android. |
| Texto | Los límites del editor Android se comprueban antes de escribir archivos: 48.000 bytes por campo y 64.000 para el editor completo, incluidas sus representaciones duplicadas. |
| Identificadores | El borrador y sus adjuntos reciben identificadores nuevos en Windows. |
| Consentimiento y sesión | Se eliminan cookies, nonces, estados de envío, recibos, rutas privadas y campos ajenos a la lista permitida. La aceptación se deja vacía. |
| Repetir importación | El mismo ZIP devuelve la copia ya importada para esa cuenta; no duplica el trabajo. La comprobación se conserva tras reiniciar. |
| Otra cuenta | Recibe su propia copia y sus propios archivos cifrados. |

Windows conserva hasta 1.000 recibos recientes de importación por propietario, cifrados en la base local. Si el borrador de una importación se ha eliminado, volver a importar su ZIP crea una copia nueva. Los límites de campos que ya aplicaba Windows siguen siendo válidos y pueden rechazar contenido excepcionalmente largo antes del guardado.

## Guardado y comprobaciones

Antes de modificar la base local se comprueban la estructura ZIP, el directorio central, los encabezados locales, los descriptores de datos, CRC, tamaños, SHA-256, firmas binarias y el manifiesto. Se rechazan rutas arbitrarias, enlaces simbólicos declarados en el ZIP, entradas duplicadas o inesperadas, expansión comprimida excesiva, formatos desconocidos y archivos truncados. No se extraen las rutas declaradas por el ZIP: los adjuntos se escriben con nombres nuevos dentro del directorio privado de la aplicación.

Los archivos se cifran y sincronizan al disco antes de confirmar el borrador y su recibo de importación en una única transacción SQLite. Un fallo normal elimina los archivos provisionales sin modificar los borradores existentes. Si no puede determinarse el resultado durable de una escritura, se conservan los archivos cifrados para evitar borrar datos que pudieran haber quedado confirmados.

Los diálogos del proceso principal deben volver a comprobar la cuenta y el flujo de autorización después de esperar la respuesta del usuario. Las acciones de importación/exportación no se exponen como acceso arbitrario al sistema de archivos desde la interfaz.

## Evidencia de compatibilidad

Las fuentes de referencia se recuperaron de `UMA-Fuentes-Android-1.4.2.zip`, cuyo SHA-256 es `4ab845aaa3e7303688be8cb47df3afe4386874c34cd11cc1d080467984ebad3c`. El árbol reconstruido se verificó como `8821e7f9a7083430d45bfb509b90af61e590a7bb`.

`tests/compatibility/android/` incluye **sin modificaciones** `DraftArchive.java` y `DraftFields.java` de esa fuente. `PROVENANCE.json` contiene sus hashes. El adaptador de prueba `DraftTransferInterop.java` es código de pruebas separado.

Ejecuta, después de compilar TypeScript:

```sh
node --test tests/draft-transfer.test.cjs
node tests/compatibility/verify-draft-interop.cjs
```

La segunda comprobación compila y ejecuta Java: crea un ZIP mediante `java.util.zip.ZipOutputStream`, lo importa Windows, reabre su base cifrada, comprueba que no se duplique y exporta otro ZIP. El lector original Android valida la copia exportada y sus bytes. La prueba también ejecuta la lista de campos permitidos original.

El resultado se escribe en `test-results/draft-transfer/interop-result.json`. Esto acredita la compatibilidad del formato y del lector Java; **no equivale a ejecutar una instalación Android, Android Keystore ni la interfaz en un teléfono físico**. Las pruebas nativas Windows y la entrega del ejecutable se registran por separado en el proceso de compilación.
