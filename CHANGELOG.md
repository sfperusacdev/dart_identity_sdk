## 1.0.0

- Inicial: version inicial

## 1.1.1

- Add companycode

## 1.2.0

- integrations

## 2.0.0

- Desktop integration with identity

## 2.0.1

- update kdialog library

## 2.0.2

- Fix hot reload

## 2.0.3

- Fix no connection error message

## 2.0.4

- Fix: storage de empresa seleccionada
- Fix ui scroll
- Oculta el selector de grupo si solo hay uno

## 2.0.5

- Fix: \_router initialization

## 2.1.0

- Fix: integrations
- Add: name device

## 2.1.1

- update packages

## 3.0.0

- cambia la forma de iniciar el servicio
- Inclusión de managersdk

## 4.0.0

- refactory libary
- add refresh preferences option

## 4.1.0

- Establecer y obtener la sucursal de la empresa seleccionada

## 4.1.1

- add some delay on sync preferences

## 4.2.0

- refactor preferences manager

## 4.2.1

- embebed assets

## 4.2.2

- fix certs

## 4.2.3

- fix getString on application preferences

## 4.2.4

- fix certs

## 4.2.5

- fix getString and readString on application preferences manager

## 5.0.0

- add custom criteria on session validation
- fix session date time zone

## 5.0.1

- use timestamp on session

## 5.0.2

- fix timestamp parse

## 5.1.0

- add getLicenceCode

## 5.2.0

- Refresh session operation

## 5.2.1

- fix intl packages `intl: ">=0.17.0 <0.19.0"`

## 5.2.2

- fix error message

## version: 5.2.3

- fix domain stored value, login form

## version: 5.2.4

- Removed 'created' and 'updated' fields from preferences records for better data management.

## version: 5.2.5

- Add firstOpen flag to SessionManagerSDK, true after login

## version: 5.3.0

- Env variable: LOCAL_IDENTITY_ADDRESS
- Defaults : ["https://localhost:10206", "https://local.identity.sfperusac.com:10206"];

## version: 5.4.0

- Identity store data
- Sync preferencias

## version: 5.5.0

- Sistencia proxy

## version: 5.6.0

- Servidor de logs http://localhost:30069

## version: 5.6.1

- fix: sqflite default factory warning

## version: 5.6.2

- fix: fix log server content type

## version: 5.6.3

- fix: fix log init

## version: 5.6.4

- fix: fix insert log

## version: 5.6.6

- fix: update devapp2

## version: 5.6.7

- fix: update devapp2

## version: 5.6.8

- fix: update libraries

## version: 5.7.0

- refactor: service

## version: 5.7.0

- fix soundpool

## version: 5.7.2

- replace soundpool to audioplayers

## version: 5.7.3

- Change preferencias server

## version: 5.8.0

- Refactorizacion

## version: 5.8.1

- Utilidades checkPermissions, checkAnyPermission y checkPermissionStartsWith

## version: 5.8.2

- Fix: AppPreferences

## version: 5.8.3

- Add onChange on CustomTextFormField

# version: 5.9.0

- Add ControlledText

# version: 5.10.0

- Add TrackedBinaryState

# version: 5.10.1

- TrackedBinaryState, add isEmpty and isNotEmpty

# version: 5.11.0

- Imanges picker, from file or camera

# version: 5.12.0

- add text styles

# version: 5.13.0

- add kdialogs source code

## version: 5.13.1

- implement entry storage using JSON structure under single key

## version: 5.13.2

- fix getEntry

## version: 5.13.3

- fix CustomTextFormField

## version: 5.13.4

- fix select options

## version: 5.13.5

- add dismissKeyboard flag to control auto unfocus behavior

## version: 5.13.6

- add getValueOrNull method to return null if empty and support optional trim

## version: 5.13.7

- add conditional getBytes/getBase64 methods

# version: 5.14.0

- add conditional getBytes/getBase64 methods

## version: 5.14.1

- add showAllowedDatesPicker

## version: 5.14.2

- fix appbar search

# version: 5.15.0

- feat: método download con soporte GET/POST

# version: 5.16.0

- Centraliza la gestión del menú principal y sus elementos, evitando que cada aplicativo maneje la lógica individualmente. Esto permite validar de forma centralizada y propagar las validaciones de manera más consistente

## version: 5.16.1

- fix package

## version: 5.16.2

- fix sync preferences
- define default theme

## version: 5.16.3

- fix prefs

## version: 5.16.5

- fix authority, en el query de licencias

## version: 5.16.6

- fix authority,esta es la buena

## version: 5.16.7

- Implemented type-safe read methods for bool, int, double, string, stringList, json, and raw
- Added normalization for boolean parsing using PostgreSQL-compatible values
- Handled values stored as JSON-encoded strings for all supported types
- Ensured single scalar values are wrapped in list for readStringList
- Removed unnecessary jsonDecode from native SharedPreferences types

## version: 5.16.8

- add script para generar keys de las preferencias

## version: 5.16.9

- fix preferences keys value

## version: 5.16.10

- fix input

# version: 5.17.0

- fix loading dialogs

# version: 5.17.1

- Uses HardwareKeyboard to capture key events from physical scanners
- Configurable scan timing, character filtering, and propagation control
- Triggers callback when valid scan is detected
- Supports Zebra TC15 and similar devices

# version: 5.17.2

- fix tracked bytes

# version: 5.17.3

- add X-Origin header

# version: 5.17.5

- fix null en preferencias
- la lectura de preferencias ahora devuelve un valor no null

# version: 5.17.6

- on refresh preferences event

# version: 5.18.0

- fix validacion de permisos
- about dialog

# version: 5.19.0

- fix sql upgrade

# version: 5.20.0

- add onSuffixIconLogTab

# version: 5.20.1

- fix api response error

# version: 5.20.2

- integracion url con manager sdk

# version: 5.20.3

- remove dotenv

# version: 5.21.0

- add InternetService for checking real internet connectivity

## 5.22.0

- Added database manager screen with support for listing, exporting (ZIP), and deleting local SQLite databases, including WAL/SHM files.
- Added bulk action to delete all local databases with confirmation.

## 5.22.1

- fix camera qr scan

## 5.22.2

- Agrega callback `onInputSettled` para ejecutar acciones cuando el input queda estable (debounce).
- Ejecuta `onInputSettled` también al perder foco y al hacer submit (incluye escaneo por PDA/QR).
- Dispara `onInputSettled` al inicio del widget (post-frame) para exponer el estado inicial.
- Permite configurar el delay vía `inputSettledDelay` (default: 500ms).
- Limpieza interna: cancelación de timers y listeners para evitar ejecuciones duplicadas y leaks.

## 5.22.3

- Permite copierar error

## 5.22.4

- fix exporta db name

## 5.22.5

- add service-id flag and improve error logging

## 5.22.6

- add base home page

## 5.22.7

- Se agregó soporte para queries con parámetros en `QueryController`.
- `QueryController` ahora utiliza dos genéricos `<T, Q>` para manejar el tipo de datos y el tipo de query.
- Se añadió soporte para `initialQuery`, `updateQuery` y `refetch`.
- `QueryView` fue actualizado para soportar el nuevo `QueryController<T, Q>`.
- Mejora en la flexibilidad del controlador para manejar requests dinámicos.

## 5.22.7

- QueryController recive un FutureOr

## 5.23.0

- Se añadió soporte para manejar `TimeOfDay` en `TextEditingCController`
- Se agregó el constructor `TextEditingCController.withTime`
- Se implementaron los métodos `setTime` y `getTimeOrNull`
- Las horas ahora se muestran al usuario en formato de 12 horas (`hh:mm AM/PM`)
- El valor interno de hora se almacena en formato `HH:mm`
- `getDatetimeOrNull` ahora puede interpretar valores de hora y devolver un `DateTime` con la fecha actual y la hora del controller
- Refactorización del controller para reducir duplicación de código y mejorar legibilidad

## 5.23.1

- fix

## 5.23.2

- fix

## 5.23.3

- Refactor `ControlledText` using `CustomTextControllerObserver`
- Extract controller text listening into reusable widget

## 5.23.4

- add setSelectOption method to CustomTextControllerObserver

## 5.24.0

- sqlite in memory

## 5.24.1

- fix Scaffold
## 5.24.2

- fix, buscar por codigo en select dialog

## 5.24.3

- fix, kdialogs no se muestra cuando no hay opciones 

## 5.24.4

- Database manager: exportar schema (.sql) desde `sqlite_master` y compartir.
- Database manager: importar DB desde `.zip` con validación (db + wal/shm/journal), dominio sugerido editable y confirmación de reemplazo.

## 5.24.5
- Add logout event


## 5.24.6
- store session device id

## 5.24.7
- fix logout callback execution

## 5.24.8
- add semantic session lifecycle callbacks

## 5.25.0
- add support to sync data

## 5.25.1
- add support to override service urls

## 5.25.2
- fix override urls

## 5.25.3
- fix override urls on on debug and profile models

## 5.25.4
- add SQLite table explorer from table sync page
- add paginated SQLite records view with delete actions for tables and records
## 5.25.6
- fix override service url

## 5.25.7
- add enabled flag to BarcodeScannerListener
- align scanner listener docs and character filtering
- require Flutter 3.22 or later

## 5.25.8
- add kdialogs documentation
- add pre-validation support to async progress dialogs
- fix kdialogs async options, loading, selection and content helpers

## 5.25.9
- fix: bool warning en sql con _sanitizeMap

## 5.25.10
- fix: inicializa grupos de sincronizacion sin esperar

## 5.25.11
- fix: fix descripcion de la sucursal

## 5.25.12
- fix: add some delete before start to sync tables

## 5.25.13
- fix: lista de sucursales

## 5.25.14
- fix: fix SearchAppBar

## 5.25.15
- fix: fix loading message

## 5.26.0

- Agrega actualización de APK desde el login.
- Consulta y comparación automática de versiones disponibles.
- Nueva pantalla para descargar e instalar actualizaciones.
- Muestra progreso de descarga y reutiliza APKs ya descargados.
- Abre la configuración de permisos de instalación de Android automáticamente.
- Permite configurar un instalador de APK personalizado mediante callback.

## 5.26.0

- fix table sync

## 5.26.2
- just update

## 5.26.3

- remove loading message

## 5.26.4

- fix loading, en busqueda de actualizacion

## 5.26.5
- open install permission settion, on long press

## 5.26.6
- Updates table synchronization to consume the V2 schema metadata.
- Creates and reconciles the local SQLite schema, including columns, types, constraints, and indexes.
- Applies schema changes transactionally and preserves synchronization metadata.

## 5.26.7

- Agrega búsqueda por nombre en la lista de tablas SQLite.
- Agrega búsqueda de registros en todas las filas de una tabla, con paginación de resultados.
- Reduce de 100 a 50 los registros por página y optimiza su visualización con carga de filas bajo demanda.

## 5.26.8

- Valida la sesión con el vencimiento `exp` del JWT en lugar del cambio de día; conserva la regla personalizada de validación.
- Renueva el token automáticamente antes de vencer, incluso después de restaurar una sesión, sin cerrar sesiones vigentes por falta de conexión.
- Muestra el diálogo de sincronización una vez al día solo al abrir la app con conectividad, sin interrumpir al usuario al reconectar.
- Espacia los intentos automáticos de sincronización tras fallos de conexión, sin limitar la sincronización manual.

## 5.27.0

- Agrega `TimeManagerSDK` como referencia horaria configurable, activa por defecto en Android, con sincronización contra `/time` antes del login. Sin una referencia utilizable, el login no envía credenciales. Ver `TIME_MANAGER.md`.
- Integra el motor de Table Sync en el SDK y agrega `SyncPending.newValue()` para identificar cambios locales pendientes.
- Envía únicamente filas marcadas con `_sync_pending` y confirma la versión enviada sin sobrescribir ediciones locales posteriores.
- Aplica descargas, confirmaciones, retención y checkpoint en una misma transacción SQLite; utiliza el timestamp del servidor para el checkpoint y la retención.
- Incorpora snapshots FullSync de solo descarga, incluidos snapshots vacíos, preservando filas pendientes.
- Agrega `resyncTable` y recuperación de checkpoints al recrear tablas o habilitar sus descargas.
- Convierte 0/1 a booleanos exclusivamente en columnas declaradas booleanas, conserva null y rechaza respuestas con claves duplicadas.
- Agrega métricas de duración de las fases SQLite mediante el logger de sincronización.
- **Actualización requerida:** Table Sync utiliza el contrato de `identitysdk v0.85.0` (`data.sync_at` y metadata `full_sync`). Los escritores locales deben actualizar datos, `sync_at` y `_sync_pending` atómicamente; las filas existentes comienzan sin pendientes y actualizar solo `sync_at` ya no provoca su envío. Ver `lib/table_sync/PENDING.md`.

## 5.27.1

- Corrige el contraste del texto, placeholder y cursor en los buscadores de tablas y registros SQLite y en `SearchAppBar`, utilizando el color del texto del AppBar para adaptarse a barras claras y oscuras.

## 5.27.2

- Reemplaza el diálogo de preferencias por una página con búsqueda por nombre y valor, siguiendo el patrón del buscador de tablas SQLite.
- Oculta las claves `table_sync_*_last_run` en el listado de preferencias.
- Muestra debajo de la sucursal la incertidumbre horaria estimada en milisegundos, actualizada cada segundo, o `—` cuando no está disponible.

## 5.27.3

- Muestra la incertidumbre horaria con su valor original, sin redondear ni limitar decimales.

## 5.27.4

- Muestra debajo de la sucursal el desfase entre la hora de referencia y la del dispositivo, con unidades adaptadas a su magnitud.
- Permite consultar los detalles de la referencia horaria al tocar el indicador: horas, desfase, incertidumbre, calidad, antigüedad, latencia y estado de corrección.
- Valida compatibilidad con dependencias actualizadas dentro de los rangos existentes, sin modificar sus restricciones en `pubspec.yaml`.

## 5.27.5

- Reutiliza el router por configuración y copia las rutas de la aplicación para evitar modificaciones y registros duplicados.
- Descarta resultados y errores de consultas pendientes después de cerrar `QueryController`, evitando emisiones y callbacks tardíos.
- Descarga los APK en archivos temporales, valida su tamaño y publica el archivo final solo al completar la descarga; registra las descargas completas para no reutilizar archivos parciales de tamaño desconocido.
- Añade 13 pruebas de regresión para el router, el cierre de consultas y la caché de descargas APK.

## 5.28.0

- Agrega `pathPrefix` opcional a `TableSyncService`, tanto en Flutter como en el núcleo Dart, para seleccionar endpoints de sincronización personalizados.
- Conserva las rutas actuales cuando se omite el prefijo y normaliza sus barras iniciales y finales.
- Permite usar instancias contra módulos independientes de `identitysdk v0.93.0`, conservando el protocolo y el algoritmo de sincronización.
- Valida en `sync_lab` la coexistencia del módulo predeterminado y dos personalizados: 139 de 144 casos aprobados, con los cinco fallos previamente aceptados y sin regresiones.

## 5.29.0

- Agrega `optimizeImage` para Android/iOS: redimensiona conservando proporciones, convierte a JPEG y permite configurar dimensión máxima y calidad.
- Agrega `optimizeVideo` para Android/iOS con salida MP4, preset 720p, audio y notificaciones de progreso.
- Expone `cancelVideoOptimization` y `VideoOptimizationCancelledException` para cancelar y gestionar la optimización de video.
- Conserva los archivos originales y devuelve archivos temporales independientes.
- Añade seis pruebas para dimensiones, errores, preservación del original, concurrencia y cancelación.

## 5.30.0

- Agrega `syncRoute` a `DefaultHomePage` para personalizar la ruta del botón de sincronización, conservando `/syncronizar` por defecto.
- Corrige la preselección de sucursal y evita actualizar el estado después de desmontar la página.
- Elimina el bloqueo global del diálogo inicial de sincronización, manteniendo el registro diario por perfil.
- Propaga `onSessionEnding` en los cierres por validación de sesión y evita confirmaciones de salida simultáneas.
- Limita los textos de usuario y sucursal para evitar desbordamientos con nombres largos.

## 5.30.1

- Elimina la línea blanca debajo del nombre de usuario en `DefaultHomePage`.

## 5.30.2

- Corrige `CustomBasicSelectFormField` para aplicar `required` al campo interno y rechazar valores vacíos o con espacios al validar el formulario.

## 5.31.0

- Busca únicamente actualizaciones estables por defecto y compara versiones beta, RC y estables sin ofrecer retrocesos.
- Permite incluir pre-releases durante la visita a “Actualizar aplicación” manteniendo pulsado “Buscar nuevamente” durante 3 segundos.
- Identifica las pre-releases, muestra versiones sin prefijo `v` y comunica errores de búsqueda manual.
- Agrega el skill instalable `publish-app-release` para publicar APKs en GitHub.
- Requiere que el API de preferencias entregue `prerelease` como booleano; las entradas sin ese campo se descartan.

## 5.31.1

- Conserva “Incluir pre-releases” en las preferencias locales al salir de la pantalla o reiniciar la aplicación.
- Aplica la preferencia guardada tanto a búsquedas manuales como a notificaciones automáticas, desactivada por defecto.
- Al desactivarla, espera una versión estable superior sin ofrecer retrocesos.

## 5.32.0

- Sincronización: interpreta `read_only` por columna en la metadata v2 y omite esos campos al subir filas, conservando su descarga y almacenamiento local.
- Las claves primarias siempre se envían, incluso si aparecen marcadas como solo lectura; la propiedad ausente conserva el comportamiento anterior.
- Usa la metadata actual de cada `syncGroup` y `resyncTable` en memoria, sin migraciones SQLite ni cambios en pendientes y confirmaciones.
- Actualizaciones: usa `notify_update` para determinar cuándo mostrar avisos automáticos, respetando el canal seleccionado; la búsqueda manual sigue ofreciendo la última versión disponible.
- Incluye documentación y pruebas de los umbrales de aviso de actualizaciones.
