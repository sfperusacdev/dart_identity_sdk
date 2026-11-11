# Plan: sesión persistente, renovación de token y diálogo diario

## Objetivo acordado

- No pedir login al cambiar el día. Mantener la sesión mientras el JWT sea válido y renovar el token antes de que venza.
- Mostrar el diálogo de sincronización **una vez por día al abrir la app**, al llegar a `/home`, aunque el usuario no haya vuelto a iniciar sesión; únicamente si hay conectividad y el JWT sigue vigente. No interrumpir al usuario a medianoche ni al recuperar la conexión.
- Mantener independiente la programación de sincronización de datos y la renovación del token.
- Sin conexión se puede continuar trabajando con datos locales **solo mientras el JWT esté vigente**. No se contempla un período de gracia offline después de `exp`.
- La regla `sessionValidityRule` proporcionada por una app sigue prevaleciendo; únicamente cambia la validez predeterminada.
- Los grupos de tablas automáticos deben espaciar sus intentos tras fallos de conectividad, sin limitar los intentos manuales.

## Estado actual

- `lib/src/managers/session_manager.dart`: la sesión completa se guarda como JSON en `SharedPreferences` (clave `dart_identity_sdk_session_storage`) y se mantiene en memoria. `hasValidSession()` compara el día local de `time_stamp` con el día actual. `refreshToken()` es manual y solo funciona si la sesión sigue vigente.
- `lib/src/router.dart`: la validez decide la ruta inicial (`/home` o `/login`). `lib/widgets/home/default_home_page.dart` vuelve a validarla al abrir `/home`.
- `lib/src/services/login.dart`: configura la URL de identidad únicamente al hacer login; después de reiniciar la app, el valor estático `_identityURL` no se restaura, algo que hay que resolver antes de renovar tokens automáticamente.
- `DefaultHomePage` inicia los grupos configurados con `startConfiguredGroups()` al abrir `/home`, pero solo muestra el diálogo si `SessionManagerSDK.ifFirstOpen` es verdadero (login nuevo), además de requerir `showSyncDialogPreferenceKey` habilitada y `TableSyncBloc` disponible.
- `showTableSyncDialog()` usa `syncOnInit: true` por defecto: sus elementos lanzan sincronizaciones. `startConfiguredGroups()` también puede sincronizar los grupos con `syncOnStart`. `syncGroup()` evita ejecuciones simultáneas del mismo grupo, pero no evita volver a ejecutarlo cuando la primera ya terminó.
- `TableSyncService.syncGroup()` detecta la falta de internet y omite la sincronización con un error. En `DefaultHomePage._prepareSession()`, cualquier excepción (incluida una eventual falla de red en `onSessionReady`) provoca `logout()`; hay que evitar que esto borre una sesión aún vigente por un fallo de conectividad.

## Contrato confirmado del servidor

- Servicio: `/home/kevin/projects/sark/identityservice` (solo consulta; no se requieren cambios allí).
- `GET /v1/login/refresh-token` recibe el JWT actual **sin `Bearer`** en `Authorization`; exige que todavía sea válido (`internal/auth/routes.go`, `security/jwt_service.go`).
- La respuesta incluye `data.token`, `data.date` y `data.time_stamp`. El servidor genera un JWT nuevo conservando la duración original (`iat` a `exp`), que depende de la configuración o del tipo de aplicación; **no fijar 24 horas en el SDK**.
- El JWT contiene `exp` en segundos Unix; `time_stamp` de la respuesta está en milisegundos y no es la fecha de vencimiento.

## Implementación propuesta

1. **Validez:** leer y validar el formato del claim `exp` del JWT en `hasValidSession()`. Sesión válida solo si `DateTime.now()` es anterior a `exp`; token ausente, malformado o sin `exp` implica sesión inválida. Mantener documentada la interacción con `sessionValidityRule` para no cambiar silenciosamente los contratos de las apps que ya la usan. Leer el payload en cliente solo orienta el flujo de UI; el servidor continúa verificando firma y autorización.
2. **Renovación:** programar una renovación poco antes del vencimiento (propuesta: 5 minutos; ajustar para tokens de vida corta). Reprogramar con el `exp` del nuevo token y persistir el resultado. Comprobar al iniciar y al reanudar la aplicación: los temporizadores pueden pausarse en segundo plano. Evitar renovaciones concurrentes y cancelar programación al cerrar sesión. Resolver la URL del servicio también para sesiones restauradas, no solo después del login.
3. **Fallos y trabajo offline:** si falla la red durante el refresh, conservar la sesión **solo hasta `exp`**, permitir el trabajo local y reintentar sin generar un bucle de solicitudes; no transformar un error de conectividad de `/home` en un `logout()` si el JWT sigue vigente. Si el servidor rechaza el token o ya expiró, solicitar login, también sin internet. No asumir que `/refresh-token` permite renovar un token vencido. La falta de conectividad no debe bloquear la apertura de `/home` con sesión vigente.
4. **Diálogo diario:** sustituir el criterio `ifFirstOpen` por una fecha local de última apertura persistida en preferencias del dominio/usuario. Evaluar **solo al abrir la app** y llegar a `/home`: si corresponde ese día, la preferencia está activada, el proveedor de sincronización está presente, el JWT es válido **y hay conexión**, mostrarlo y registrar la fecha. Si no hay conexión, no mostrarlo ni marcarlo como mostrado; se evaluará de nuevo **en la próxima apertura de la app**, no al reconectar ni mediante un listener de conectividad que interrumpa tareas en curso. Tampoco dispararlo automáticamente al reanudar la app solo porque volvió la conexión. Mantener la apertura manual disponible.
5. **Evitar duplicados:** coordinar el `syncOnInit` del diálogo con `syncOnStart` de los grupos para que la apertura diaria no vuelva a lanzar los mismos grupos justo después de su sincronización de arranque. Preservar las sincronizaciones configuradas y la visualización de su estado en el diálogo.
6. **Protección de sincronización automática:** compartir una pausa progresiva entre grupos tras un fallo (5, 10, 20 y hasta 40 minutos); no acumular intentos perdidos. Las acciones manuales no pasan por esa pausa y siguen intentando sincronizar inmediatamente.

## Verificación

- Tests de `exp`: token vigente, instante exacto de vencimiento, token inválido y cambio de medianoche sin vencimiento.
- Tests de renovación y modo offline: sesión restaurada tras reinicio sin internet y token vigente, app en segundo plano/reanudación, éxito con nuevo `exp`, llamadas concurrentes, error de red sin cierre anticipado, vencimiento offline y rechazo del servidor. Comprobar que un error de conectividad en la preparación de `/home` no borra una sesión válida.
- Tests del diálogo: login nuevo y sesión restaurada; una sola aparición por día local con conexión, reapertura el mismo día, día siguiente, preferencia deshabilitada y ausencia de `TableSyncBloc`. Si se abre sin conexión, queda pendiente hasta una **nueva apertura con conexión**: reconectar mientras la app sigue abierta no muestra nada ni inicia una sincronización por ese motivo.
- Comprobar que la apertura del diálogo no provoca sincronizaciones duplicadas y que el logout cancela renovaciones pendientes.

> Este documento registra las decisiones acordadas. La implementación está en `lib/src/managers/session_manager.dart`, `lib/widgets/home/default_home_page.dart` y `lib/table_sync/`, con pruebas en `test/`.
