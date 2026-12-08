# Instancias y prefijos HTTP

```dart
final sync = TableSyncService(
  serviceID: 'com.sfperusac.cartillas_api',
  pathPrefix: '/cartillas',
);

await sync.syncGroup(grupo);
```

`pathPrefix` es opcional, con `''` por defecto. Se aplica a las solicitudes de
metadata y sincronización, incluido `resyncTable`. Con `/cartillas` se usan:

- `/cartillas/v2/sync_data/tabla_info`
- `/cartillas/v1/sync_data/sync`

Las barras iniciales/finales del prefijo se normalizan. Omitirlo conserva las
rutas actuales. La misma opción está disponible en el núcleo Dart puro.

El prefijo debe coincidir con el módulo configurado en el backend. Selecciona
el endpoint, no cambia nombres de tablas ni checkpoints SQLite. Para guardar
datos distintos con el mismo nombre de tabla, se requieren bases independientes.
