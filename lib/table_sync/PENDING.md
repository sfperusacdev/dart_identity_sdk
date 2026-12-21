# Escrituras locales con pendientes

Las tablas editables con `deleted_at` reciben la columna local
`_sync_pending INTEGER NOT NULL DEFAULT 0`. Se respeta `read_only`;
las tablas FullSync son de solo descarga.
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
recibido gana.

## FullSync y recuperación (etapa 3)

La metadata `full_sync` distingue snapshots de incrementales. FullSync reemplaza
las filas confirmadas con el snapshot autorizado, incluso si viene vacío, y no
aplica retención local adicional. El reemplazo y el checkpoint son atómicos.
Las filas pendientes existentes se conservan aunque el snapshot contenga la misma
clave o no la incluya; tampoco se suben ni se confirman en modo FullSync.

El backend rechaza escrituras FullSync. `FullSync` junto con `WriteOnly` es una
configuración inválida. Las tablas incrementales sin `deleted_at` son read-only.

Una tabla local ausente o una transición de write-only a descargable reinicia
su checkpoint al `start_sync` de la metadata. Una tabla vacía por sí sola no
provoca ese reinicio, y un rebuild que conserva datos tampoco.

Para solicitar recuperación explícita de una tabla:

```dart
await service.resyncTable('mi_tabla');
```

Este método obtiene metadata actual, reinicia a `start_sync` y sincroniza
normalmente. No borra datos ni pendientes antes de contactar al servidor. Si
falla la petición, conserva las filas y el checkpoint reiniciado para reintentar.
El alcance histórico sigue limitado por `start_sync`, no necesariamente por cero.

## Fidelidad (etapa 4)

El envío convierte 0/1 de SQLite a booleanos exclusivamente en columnas declaradas
`boolean`; conserva null y no modifica columnas numéricas. Las claves compuestas
se distinguen por sus componentes, y una respuesta con claves repetidas se rechaza
antes de confirmar pendientes.

El backend conserva enteros JSON dentro del rango de su columna sin pasar por
float64. En cada fila, omitir un campo conserva su valor existente y enviarlo
como null escribe NULL si la columna lo permite. Una fila nueva sigue sujeta
a las restricciones de inserción de PostgreSQL.

## Columnas de solo lectura

La metadata v2 puede indicar `read_only: true` en una columna. El cliente la
descarga y almacena normalmente, pero omite ese campo al subir filas nuevas o
existentes; no lo envía como `null`. Las PK siempre se envían, incluso si la
metadata las marca. Si falta la propiedad, se conserva el envío habitual.

La lista se utiliza en memoria durante cada `syncGroup` o `resyncTable`, desde
la metadata recién consultada, sin migraciones SQLite. El filtrado no modifica
la fila local ni el seguimiento de pendientes: una edición solo de estos
campos sigue enviando y confirmando la fila pendiente.

También pueden marcarse columnas internas. Omitir `sync_at` en la fila no omite
el checkpoint de la petición; el servidor sigue asignando la fecha. Marcar
`deleted_at` impide enviar los borrados lógicos mediante esa columna.
