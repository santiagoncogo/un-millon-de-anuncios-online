# UMA 176 · punto de recuperación

Este manifiesto identifica el código ensayado y los ZIP temporales generados por [Actions](https://github.com/santiagoncogo/un-millon-de-anuncios-online/actions/runs/53122244935). Los ZIP caducan. Su huella no es la del ejecutable extraído. El respaldo persistente de los paquetes y los informes se guarda en privado.

## Procedimiento de actualización bajo petición

1. Consultar la revisión vigente en todas las pistas y la versión disponible para el grupo objetivo. No intervenir si hay otra revisión que deba continuar.
2. Crear una rama desde la revisión de partida indicada en el inventario privado o desde una posterior comprobada. Mantener los cambios nuevos. Usar un código mayor que todos los ya enviados.
3. Sincronizar la versión de Flutter, recursos del instalador, tema hijo, PWA y comprobadores de versión. Revisar el conjunto de pruebas de actualización con versiones anterior, igual y posterior.
4. Usar las pruebas de esta rama con Flutter 3.35.7. En privado, comprobar el manifiesto, la clave de subida registrada, la identidad de Firebase de la app pública, la compatibilidad con páginas de 16 KiB y la coincidencia APK/AAB.
5. Probar con cuentas de laboratorio el servidor de destino, la entrega de avisos dirigida y la actualización desde Play. Evitar distribuir un APK de subida como si tuviera la firma de instalación de Play o de Directa. No publicar un EXE sin una firma apta para el canal.
6. Si se autoriza el envío y pasan las verificaciones, abrir la pista existente y revisar el borrador antes de enviarlo. Comprobar que grupos y territorios se conserven. Registrar estado y resultado en el inventario privado. Avisar únicamente cuando se confirme la disponibilidad real para participantes autorizados y no avisados anteriormente.

## Qué se ensayó

La navegación de laboratorio y las comprobaciones en WordPress con SQLite usan datos ficticios. Los escenarios de conductor y flota se ejecutaron por separado en dos configuraciones. Las 108 respuestas validadas por Dart corresponden a pruebas de contrato, no a viajes adicionales. La 176 todavía requiere validación en dispositivos y con la configuración del sitio antes de la distribución.

Las fuentes privadas, la firma, los documentos de recuperación, los usuarios y los paquetes de Play no forman parte de esta rama.
