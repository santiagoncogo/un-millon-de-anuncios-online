# Registro de aceptación — Windows 0.3.0

Fecha: 5 de diciembre de 2026 · Africa/Malabo.

## Estado de implementación

La compilación incorpora instalador NSIS x64, portable y empaquetado MSIX. Las pruebas nativas de esta revisión están pendientes de ejecución; este documento se completa con sus resultados antes de entregar los nuevos binarios.

## Cobertura preparada

- Pruebas JavaScript de persistencia, sincronización, seguridad, perfiles/canales y validación de paquetes.
- Arranque local y de la aplicación empaquetada sin conexión configurada en el cliente.
- Edición portable ejecutada desde su lanzador y dos procesos independientes sobre el mismo perfil sintético.
- Instalación del EXE auténtico 0.2.0 y actualización a 0.3.0; comparación del perfil y recuperación del borrador cifrado y favorito anteriores.
- MakeAppx con validación y comprobación del contenido desempaquetado.
- MSIX de pruebas instalado con certificado temporal del runner; activación Windows y comprobación de identidad nativa, arranque y conservación entre procesos.
- Capturas auténticas del contenido de la ventana para preparar la ficha de la tienda.

## Identidad y formatos

El cliente usa versión 0.3.0; el MSIX usa 1.3.0.0. La identidad de prueba no representa un registro de Partner Center. El candidato Store sólo se genera cuando se proporcionan los valores exactos del producto. El generador no firma ni presenta una aplicación en nombre del titular.

## Límites

El entorno previsto de CI es Windows Server 2025. Las pruebas con conexión desactivada en el cliente no equivalen a desconectar físicamente un equipo Windows 11. Cerrar y abrir procesos no equivale a reiniciar Windows.

Permanecen pendientes la aceptación en Windows 11 limpio, el reinicio completo del sistema, el inicio de sesión y la publicación integrados con una cuenta real, las notificaciones visuales y la certificación WACK. El paquete de prueba, la ficha preparada y las capturas no representan una publicación aprobada por Microsoft.

MSIX, portable y NSIS utilizan perfiles independientes. La actualización NSIS conserva el perfil NSIS; no se ha implementado una migración automática EXE→MSIX ni una transferencia DPAPI entre usuarios u ordenadores.
