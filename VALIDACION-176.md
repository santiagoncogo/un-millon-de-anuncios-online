# UMA 2.0.33 (176) · candidata de laboratorio

La referencia recuperable es el commit f4f02cb2d0aeb313d8f23e7921617d0964edb820 de la 175. Esta rama de pruebas no modifica main ni distribuye versiones a usuarios.

## Cambios del cliente

- Inicio muestra el primer lote público válido al arrancar sin caché. Solo después de recibir y validar todas las páginas se actualizan el almacenamiento y la revisión local.
- El buscador usa filtros de categoría cuando se activa la opción de comercio. Solo aparecen atributos disponibles en el catálogo. Las recomendaciones excluyen los retirados y evitan usar ubicaciones no publicadas.
- Transporte añade gestión de flota, solicitudes y acuerdos sujetos a la autorización del servidor. Las operaciones nuevas necesitan el módulo privado correspondiente. Un fallo del servidor debe ofrecer reintento sin confirmar el cambio. Se conserva la ruta previa de registro.
- Se actualizan metadatos del instalador, PWA y verificación de paquetes. Directa y Play conservan identificadores independientes.

## Validación y recuperación

Ejecutar las pruebas de Flutter con 3.35.7 y las de PWA con Node. La rama de integración ensaya web y Windows en máquinas temporales. No publica en Play ni en Releases. Los paquetes de laboratorio no son distribución estable. El AAB se prepara y comprueba únicamente en privado. La configuración protegida y la firma se administran por separado.

Antes de desplegar se requieren pruebas con los complementos de destino, copias verificadas y revisión en dispositivos. Comprobar el estado de Alpha y el mayor código ya cargado. Nunca reemplazar una revisión en curso por este flujo. Para volver al estado previo del código usar una rama nueva desde la referencia anterior. Una reversión en Play necesita un código mayor y aprobación independiente.
