# UMA · Moderación de anuncios 1.0.0

Esta extensión se instala aparte de UMA Flutter 2027. Conserva el complemento original y las decisiones de los moderadores.

## Qué cambia

- El panel consulta tanto `mv_listing` como los anuncios reconocidos por UMA entre las entradas de WordPress. Filtra por permisos antes de paginar. No incorpora entradas ordinarias a la cola.
- La aprobación conserva la autorización, el bloqueo y la comprobación de revisión originales. Una respuesta incoherente con el estado guardado produce HTTP 412. El complemento no fuerza una segunda publicación.
- En **Herramientas → Revisión UMA**, los editores y administradores autorizados pueden remitir un borrador individual válido a pendientes. Esa acción requiere confirmación y no publica el anuncio. No hay migración por lotes.

## Instalación y reversión

1. Conserva el respaldo de la versión original y verifica la compatibilidad en una copia de prueba. Esta entrega se ha probado sobre UMA Flutter 2027 2.0.14.1. El código admite también 2.0.14.2 únicamente si su módulo de edición es idéntico.
2. Descarga [UMA-Moderacion-1.0.0.zip](https://raw.githubusercontent.com/santiagoncogo/un-millon-de-anuncios-online/9c1be2a099a1cfa7c217de61ecf660221e84a201/uma-web/moderacion-2027/UMA-Moderacion-1.0.0.zip) y verifica su SHA-256 con `Get-FileHash .\UMA-Moderacion-1.0.0.zip -Algorithm SHA256`. El valor esperado es `68f189ea5a3572151b664886827f0ff5f658c16fe8786b6424df393646c28d15`.
3. En **Plugins → Añadir plugin → Subir plugin** selecciona únicamente ese ZIP. Mantén activo UMA Flutter 2027. La activación comprueba la fuente de edición y guarda una copia privada sin autocarga en WordPress. Si se rechaza la versión o falla la copia, detén la instalación.
4. Para retirar la corrección, desactiva solo **UMA · Moderación de anuncios**. Conserva la copia interna. Desactivar la extensión no cambia el estado de los anuncios que hayan gestionado los editores.

## Pruebas reproducibles

La [ejecución con WordPress y MySQL](https://github.com/santiagoncogo/un-millon-de-anuncios-online/actions/runs/52617937055) usa la revisión `b9af6ec2f72ed8c9471b707b16a0c093bd93393b`. El flujo comprueba el ZIP, PHP, JavaScript y las rutas REST. Prepara una base temporal y usa cuentas y anuncios ficticios. La autenticación del puente se simula. Se comprueban las capacidades de los roles reales de WordPress y la visibilidad pública de los registros en esa base. No se contacta con el sitio para ejecutar las pruebas.

Las aplicaciones instaladas consumen las rutas del servidor cuando se conectan. El archivo `mensajes-flutter.patch` propone mensajes más precisos para una futura compilación compatible con la revisión `5d2625fcb817a64122605963e5475ddfc0652eb9`. El ZIP del complemento no sustituye los binarios nativos.
