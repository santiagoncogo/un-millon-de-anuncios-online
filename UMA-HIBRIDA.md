# UMA para Android y Windows · 2.0.18 (161)

El código nativo de ambos clientes usa los mismos servicios públicos de UMA. La web de Flutter conserva su propia distribución. Los cambios en uma-web disponen de verificación PHP independiente. No se reconstruyen los clientes por cambios exclusivos de WordPress.

## Gestión

1. Instalar una sola vez el complemento uma-hybrid en el WordPress de UMA, manteniendo activo UMA Flutter 2027. Se puede desactivar y reactivar el complemento nuevo independientemente del tema. No cambia el tema padre ni el hijo.
2. En Ajustes → UMA · Aplicaciones, guardar el orden de los ocho servicios, el número de anuncios por bloque, un aviso y hasta seis enlaces a páginas publicadas sin contraseña. El texto editorial se muestra tal como se escribe. Al activar el complemento no se establece ningún aviso ni enlace nuevo.
3. Actualizar Android o Windows una vez. Los usuarios de Play deben usar el canal de pruebas de su instalación. No desinstalar para intentar cambiar una firma. La licencia de instalación y el canal de distribución no cambian desde WordPress.
4. Verificar en un entorno de prueba que al guardar se renueva el indicador home de /wp-json/uma-flutter/v1/revisions y que /wp-json/uma-hybrid/v1/home responde con schema 1. Abrir la portada, modificar un aviso, esperar una sincronización y comprobarlo sin reinstalar. Volver a los valores iniciales. Las páginas de WordPress se abren mediante navegador, con navegación integrada cuando Android la admite. Exigen conexión y pueden tener una sesión distinta a la nativa.

## Comportamiento

El cliente compara el indicador adicional con la última lectura correcta. Al iniciar, reanudar o actualizar manualmente vuelve a consultar. En primer plano usa la comprobación existente con espera progresiva y reconciliación de diez minutos. El tiempo real depende de la red y la caché. Excluir ambos recursos de cachés prolongadas. Una respuesta inválida no reemplaza la copia válida. Se admite una copia local de la portada durante 24 horas. Al recibir revisiones válidas sin el indicador, recupera la presentación original. Los datos privados no pertenecen a la configuración pública.

Las nuevas funciones nativas, permisos, cambios de integración o cambios incompatibles de API siguen requiriendo una versión nueva. El CSS del tema se aplica a las páginas web, no a los controles Flutter. Para revertir los ajustes basta con recuperar los valores previos o desactivar el complemento. No restaurar la base de datos sobre operaciones recientes.

## Verificación

Las pruebas de Flutter están en uma-native/test/hybrid161_test.dart. La prueba PHP se ejecuta con php uma-web/test-hybrid.php. La comprobación de instalación Windows reproduce el paquete desde el artefacto de compilación original mientras esté disponible. Las claves de subida no forman parte del repositorio.
