# Escrituras locales con pendientes

Las tablas editables con `deleted_at` reciben la columna local
`_sync_pending INTEGER NOT NULL DEFAULT 0`. Se respeta `read_only`.
La metadata no debe publicar esa columna; nunca se envía al servidor.

Cada INSERT o UPDATE de la aplicación debe asignar ambos campos en la misma
escritura:

```dart
import 'package:dart_identity_sdk/table_sync/table_sync.dart';

await db.update(
  'mi_tabla',
  {
    'nombre': nuevoNombre,
    'sync_at': timestampActual,
    '_sync_pending': SyncPending.newValue(),
  },
  where: 'id = ?',
  whereArgs: [id],
);
```

El borrado sincronizable es un UPDATE de `deleted_at` con una marca nueva.
No hay triggers ni captura automática de escrituras SQL. No usar siempre 1 ni
reutilizar la marca de una edición anterior.

## Migración

Las filas existentes empiezan en cero, sin reenvío automático, conforme al
acuerdo de migración. Las aplicaciones deben adaptar sus escritores: cambiar
solo `sync_at` ya no selecciona una fila para subida.

Los refrescos de metadata y reconstrucciones compatibles conservan la columna
y sus valores. El paso a read-only no confirma ni borra marcas existentes.

## Confirmación

- Se selecciona `_sync_pending > 0`, sin ventana de timestamps para subidas.
- La clave y marca enviadas se conservan en memoria.
- Una respuesta válida incluye `identifiers`, `payload` y `sync_at` entero.
- Confirmar actualiza la fecha local con `data.sync_at` y pone la marca en cero,
  únicamente si clave y marca aún coinciden con las enviadas.
- Una edición durante HTTP conserva sus datos, fecha y marca nueva.
- Descargar una fila no la marca como pendiente. Las filas pendientes existentes
  no se sobrescriben con descargas.
- Descargas, confirmaciones, retención y checkpoint se aplican en una transacción
  local. Ante error se revierte esa aplicación.
- La retención no elimina filas que siguen pendientes.

El backend debe incluir `data.sync_at`, igual al timestamp asignado a las filas
guardadas. Un backend antiguo sin ese campo produce un error y no confirma
pendientes. Actualizar el backend antes de distribuir el cliente nuevo.

## Checkpoint y retención (etapa 2)

El checkpoint de descarga se guarda como `data.sync_at`, en la misma transacción
que aplica descargas y confirmaciones. La retención usa ese timestamp menos los
días configurados; ya no depende del reloj del dispositivo.

El servidor consulta desde `checkpoint - 30 segundos`, inclusive. Esto permite
repetir filas recientes y recuperar commits tardíos dentro de esa ventana; no
garantiza recuperar transacciones arbitrariamente tardías. Fuera de la ventana,
una fila sin cambios deja de descargarse.

No hay deduplicación entre dispositivos: se mantiene la política de último envío
recibido gana. El reemplazo de snapshot FullSync y los reinicios por recuperación
pertenecen a la etapa 3.
