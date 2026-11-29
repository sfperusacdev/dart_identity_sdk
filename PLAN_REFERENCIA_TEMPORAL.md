# Plan de integración de referencia temporal en dart_identity_sdk

Fecha: 2026-11-29.
Estado: implementación inicial completada; pruebas físicas Android y comparación
experimental de integración con sincronización pendientes.

## Resultado de esta implementación

- TimeManagerSDK público, configuración desde initializeIdentityDependencies,
  adquisición prelogin y advertencia en UI fuera del manager.
- Persistencia, reloj Android con suspensión, detección de arranque y recuperación
  civil cuando se reinicia o no se puede verificar continuidad.
- Corrección gradual al 5%, supuesto de deriva de 50 ppm y reevaluación automática
  cada minuto mientras la app está activa. Parámetros internos iniciales,
  documentados en TIME_MANAGER.md; no constituyen garantías físicas.
- 32 pruebas del SDK aprobadas, incluidas 26 nuevas de referencia temporal.
- Análisis estático de archivos modificados sin incidencias.
- Plugin Android compilado con la aplicación example.
- Pruebas offline de 12, 24 y 48 horas realizadas con relojes controlados.
  No se conectó un dispositivo Android físico: suspensión, reinicio real y
  caracterización de deriva permanecen pendientes.
- No se modificó el motor de sincronización ni se conectaron las escrituras de
  las aplicaciones al nuevo reloj. La comparación del laboratorio completo
  usando ese adaptador corresponde a la siguiente etapa experimental.

Detalle de API, límites y comandos: [TIME_MANAGER.md](TIME_MANAGER.md).

Alcance de esta entrega: TimeManagerSDK, configuración, adquisición prelogin,
recuperación y pruebas. La conexión del reloj a escrituras de aplicaciones y al
motor de sincronización queda para una etapa posterior. No hay migración de datos
de producción en esta entrega.

## Objetivo

Ofrecer un reloj de referencia de Identity que las aplicaciones puedan usar
durante trabajo offline. Su adquisición será un proceso independiente del login,
ejecutado antes de autenticar al iniciar una jornada online. El flujo de login
siempre llama al manager; este decide si reutiliza la referencia o consulta Identity.

No modificar la respuesta del login ni acoplar el estimador al motor de
sincronización. No cambiar automáticamente la hora del dispositivo.

## Contrato disponible

Identity expone `GET /time`. Ejemplo recibido del servidor:

```json
{
  "type": "success",
  "data": {
    "Time": "2026-11-29T03:06:29.048313148Z",
    "Unix": 1795921589,
    "Unixmill": 1795921589048,
    "TimeZone": "UTC",
    "ZoneOffset": 0,
    "ReceivedAtMS": 1795921589048,
    "SentAtMS": 1795921589048
  }
}
```

Los nombres son sensibles a mayúsculas. Los dos campos nuevos son epoch UTC en
milisegundos y pueden coincidir si el handler tarda menos de un milisegundo.
El servidor añadió `Cache-Control: no-store`.

Usar la URL de Identity configurada para la licencia, no fijar el dominio del
ejemplo en el código. Resolver `/time` desde la base de Identity, no concatenarlo
al path `/v1/login`.

## Acuerdos de implementación

- Primera versión solo para Android.
- Un único `TimeManagerSDK` público y autosuficiente en
  `lib/src/managers/time/time_manager.dart`; sus modelos, adaptadores y cálculos
  están agrupados en esa misma carpeta. La implementación interna no se reexporta.
- Configuración propagada desde `initializeIdentityDependencies(timeConfig: ...)`.
  Si se omite, la funcionalidad está activa.
- Persistencia versionada en `AppPreferences.global`, separada de la sesión.
- Tras un reinicio offline, asumir que la hora del sistema conservó su continuidad.
- Recuperar primero el estado guardado; actualizar en segundo plano si hay
  conectividad y la calidad actual requiere mejora. Un fallo no destruye la referencia.
- El manager nunca abre diálogos ni cierra sesiones.
- Identity es fijo para esta implementación; no implementar cambio dinámico de
  origen durante una adquisición.
- Jornada offline habitual: 12 horas. Objetivo de diseño y validación: 48 horas,
  con escenarios a las 12, 24 y 48 horas, sin caducidad automática al alcanzar
  ese plazo. La continuidad depende de las suposiciones acordadas; la precisión
  acumulada debe medirse y no se garantiza un margen fijo durante todo el periodo.

## Configuración

Configuración técnica, sin políticas configurables de permitir/bloquear:

```dart
timeConfig: const TimeManagerConfig(
  enabled: true,
  sampleCount: 5,
  acquisitionTimeout: Duration(seconds: 30),
  highLatencyThreshold: Duration(milliseconds: 500),
  targetUncertainty: Duration(milliseconds: 100),
),
```

Los valores numéricos son propuestas iniciales para validar en pruebas, no
garantías de precisión. Cantidad de muestras, presupuesto total, umbral de
latencia y objetivo de incertidumbre serán configurables.

`highLatencyThreshold` clasifica calidad; no rechaza automáticamente una muestra.
`targetUncertainty` determina cuándo una referencia es suficientemente buena para
evitar nuevas consultas. No equivalen entre sí.

### Desactivación completa

Con `enabled: false`:

- No consultar `/time`, restaurar ni utilizar referencias guardadas.
- No iniciar actualizaciones en segundo plano.
- No advertir ni condicionar el login por referencia temporal.
- `synchronize()` devuelve desactivado, sin red.
- `now()` usa hora local expresada en UTC; `nowMilliseconds()` usa epoch local.
- La sincronización automática conserva el comportamiento anterior con reloj local.
- En esta entrega el motor de sincronización conserva su comportamiento; su
  integración futura también deberá respetar enabled.
- La información persistida puede permanecer almacenada, pero no se usa.

## Arquitectura interna

Separar cuatro responsabilidades:

1. **Transporte:** consultar `/time`, capturar mediciones y validar la respuesta.
2. **Estimador Dart puro:** calcular desfase, latencia y seleccionar muestras.
3. **Reloj de referencia:** producir `now()` y exponer calidad/antigüedad.
4. **Persistencia y ciclo de vida:** restaurar referencias válidas y detectar
   pérdida de continuidad del contador monotónico.

El flujo de ingreso del SDK ejecutará:

```text
resolver Identity de la licencia
    → TimeManagerSDK.synchronize()
    → interpretar resultado
    → autenticar
    → iniciar jornada
```

El login siempre invoca synchronize(); no calcula antigüedad, incertidumbre ni
necesidad de consultar. El manager puede responder usando una referencia suficiente
sin hacer peticiones. Agrupar llamadas concurrentes para evitar adquisiciones duplicadas.

Una reconexión permite mejorar la referencia, pero el funcionamiento offline no
depende de consultas periódicas. La detección de conectividad es solo una señal:
la petición real confirma si Identity está accesible.

### API pública acordada

```text
TimeManagerSDK.initialize()
TimeManagerSDK.synchronize()
TimeManagerSDK.now()
TimeManagerSDK.nowMilliseconds()
TimeManagerSDK.isAvailable
TimeManagerSDK.status
TimeManagerSDK.clear()
```

clear() invalida las adquisiciones en curso además de borrar memoria y almacenamiento.
Una respuesta que llegue después no puede volver a guardar la referencia borrada.

La API de adquisición devuelve un resultado explícito; no oculta errores de red
ni se limita a devolver silenciosamente DateTime.now().
El resultado distingue desactivado, válido, degradado y fallido, e informa si se
reutilizó, recuperó o adquirió una referencia. Cuando está habilitado y no hay
referencia utilizable, now() falla explícitamente; no inventa una hora confiable.

El flujo de ingreso, fuera del manager, aplica reglas fijas:

| Resultado | Acción |
|---|---|
| Desactivado o válido | Continuar con autenticación |
| Degradado pero utilizable | Mostrar advertencia y continuar |
| Fallido, sin referencia utilizable | Mostrar error y permanecer en login sin autenticar |

Al reabrir una sesión existente offline, usar la referencia recuperable sin exigir
red; si no existe una recuperable, informar que se necesita conexión para obtenerla.

### Apertura de la app: recuperación inmediata y validación en segundo plano

1. Aplicar configuración. Si enabled es false, salir sin restaurar ni programar red.
2. Tras inicializar AppPreferences, recuperar el estado local sin esperar consultas.
3. Validar continuidad del arranque o reconstruir con la hora civil según lo acordado.
4. Con una referencia utilizable, permitir que la sesión existente continúe
   conforme a sus reglas normales de validez; no modificar su expiración.
5. Una vez resuelto el origen Identity de la licencia, evaluar calidad y
   conectividad y programar una adquisición en segundo plano si hace falta.
6. Priorizar validación online de las referencias reconstruidas tras reinicio.
   Una referencia del mismo arranque que cumple el objetivo no necesita una petición.
7. Comparar las candidatas con la referencia vigente y conservar la mejor.
8. Ante errores, conservar el estado recuperado y registrar el fallo en status.
   No cerrar la sesión, abrir diálogos ni bloquear la app por ese fallo de mejora.

“Segundo plano” significa una tarea asíncrona mientras la aplicación está en
ejecución, no un servicio Android permanente ni trabajo garantizado con la app
cerrada. Considerar apertura, vuelta a primer plano y reconexión como oportunidades
de evaluación; deduplicar eventos y respetar el intervalo entre intentos.

La restauración local debe ocurrir antes de resumeSession. El lanzamiento de red
debe ocurrir después de resolver Identity; no bloquear la inicialización esperando
licencia o conectividad. Si aún no puede verificarse que el origen guardado coincide,
no presentar esa referencia como validada para un origen diferente.

Si el login llama synchronize mientras existe una adquisición de fondo, compartir
la operación en curso y su resultado, sin iniciar otra ráfaga.
Un error de actualización y la disponibilidad del reloj son datos distintos:
puede haber un error de red reciente y una referencia todavía utilizable.

Si no existe referencia recuperable, intentar adquisición cuando haya conexión,
pero no habilitar capturas que requieren TimeManagerSDK.now() como si hubiera
una hora válida. Mostrar la necesidad de conexión desde la UI, no desde el manager.

## Estimación temporal

Registrar:

- `t1`: hora cliente justo antes del envío.
- `t2`: `ReceivedAtMS`.
- `t3`: `SentAtMS`.
- `t4`: hora cliente al recibir, antes de decodificar JSON.
- Duración monotónica local del intercambio.

```text
latencia = (t4 - t1) - (t3 - t2)
delta estimado = ((t2 - t1) + (t3 - t4)) / 2
hora estimada al recibir = t4 + delta estimado
```

Validar status HTTP, envelope, tipos numéricos, orden de timestamps y coherencia
con la duración monotónica. Detectar saltos del reloj civil durante la consulta.
Definir una tolerancia pequeña de cuantización al evaluar duraciones, dado que
el endpoint usa milisegundos.

Probar inicialmente hasta cinco muestras dentro del presupuesto total configurable.
Aceptar al menos una válida; si solo se dispone de una, indicar calidad degradada.
Para finalizar anticipadamente por objetivo de calidad, exigir al menos dos
muestras compatibles que cumplan el objetivo. Una referencia sustentada únicamente
en una muestra puede usarse, pero no se considera suficientemente corroborada
para omitir futuras validaciones solo por tener baja latencia.
Elegir la muestra válida de menor latencia y conservar estadísticas de variación.
No confundir menor latencia con ausencia de asimetría.

Comparar muestras proyectándolas al mismo instante monotónico. Considerarlas
compatibles cuando sus intervalos de incertidumbre estimada se superponen.
La segunda muestra corrobora; no obliga a promediar. Dos muestras pueden compartir
un sesgo sistemático, por lo que la corroboración no garantiza exactitud absoluta.

Si solo hay una válida o no se alcanza el objetivo, conservar la mejor referencia
utilizable con calidad degradada. Si hay contradicciones no resueltas, registrarlas
en el resultado y no presentar la referencia como corroborada. Una referencia
previa utilizable no se reemplaza automáticamente por muestras contradictorias.
Una futura oportunidad permite revalidar, respetando la espera entre intentos.

### Conservar la mejor referencia

Antes de consultar, proyectar la referencia actual al instante monotónico actual.
Si está corroborada, su incertidumbre estimada cumple el objetivo y es utilizable
para el origen configurado, reutilizarla sin red.

Para comparar una candidata y la referencia guardada:

1. Proyectar ambas al mismo instante.
2. Evaluar incertidumbre, antigüedad, procedencia y diferencias entre estimaciones.
3. Adoptar una candidata compatible si mejora la calidad.
4. Si es peor, conservar la referencia existente.
5. Si la diferencia excede lo explicado por las incertidumbres, obtener muestras
   adicionales y reportar la inconsistencia si no se resuelve.
6. Persistir solo una referencia validada; un timeout o muestra inválida no elimina
   la referencia anterior.

Una referencia recuperada tras reinicio se basa en la continuidad supuesta del reloj
del sistema. No atribuirle una cota precisa arbitraria para omitir consultas:
si la incertidumbre no puede estimarse, señalarla como desconocida, mantener la
operación offline y buscar una nueva referencia cuando haya conectividad.

Una incertidumbre desconocida no se considera mejor que una candidata validada
por el solo hecho de que la referencia anterior exista. Al confirmar una candidata,
corregir gradualmente la hora expuesta si ya estaba en uso. Durante esa transición
incluir la corrección pendiente en la calidad reportada; no anunciar inmediatamente
la precisión de la candidata mientras el reloj expuesto todavía se aparta de ella.

El manager gestiona los reintentos con exclusión de adquisiciones concurrentes y
espera entre fallos; nunca entra en un bucle de consultas por no alcanzar el objetivo.

El procesamiento entre t2 y t3 se descuenta. Serialización, middleware y colas
fuera de ese intervalo siguen formando parte de la incertidumbre.

## Reloj offline

Anclar la hora estimada a una lectura monotónica:

```text
hora estimada actual =
hora estimada en el ancla + tiempo monotónico transcurrido desde el ancla
```

La calidad incluirá origen, latencia inicial, incertidumbre estimada, antigüedad
y condición de continuidad. La incertidumbre offline debe contemplar deriva con
un supuesto explícito; no presentar una precisión fija garantizada.

### Persistencia

Guardar con versión de formato:

- Origen Identity y unidad de tiempo.
- Hora estimada en el ancla.
- Lectura monotónica del ancla.
- Hora civil del sistema tomada junto con el ancla.
- Datos que permitan comprobar continuidad del arranque.
- Calidad inicial y datos necesarios para evaluar antigüedad.
- Número/condición de muestras que corroboran la referencia.
- Si hay corrección gradual: hora efectivamente entregada en el ancla, objetivo,
  ajuste pendiente y parámetros necesarios para continuar la transición.

Almacenar por separado de la sesión. La expiración de un JWT no hace desaparecer
la referencia temporal. El origen se guarda para verificar correspondencia con
la configuración fija; no reutilizar registros pertenecientes a otro origen.

| Evento | Tratamiento |
|---|---|
| App en ejecución | Avanzar con el contador monotónico |
| Cambio manual de hora | No alterar la referencia monotónica válida |
| Suspensión del dispositivo | El contador elegido debe incluir ese tiempo |
| Cierre y reapertura, mismo arranque | Restaurar solo si se puede validar continuidad |
| Reinicio del dispositivo offline | Reconstruir con tiempo civil transcurrido y crear nueva ancla monotónica; calidad recuperada |
| Reconexión | Evaluar calidad actual y consultar solo si requiere mejora |

Un Stopwatch de Dart por sí solo no permite recuperar el ancla entre procesos.
Usar en Android un contador de tiempo desde arranque que incluya suspensión,
como SystemClock.elapsedRealtime(), con un mecanismo para validar el mismo arranque.
Windows, Linux y otras plataformas quedan fuera de esta primera implementación.
La desactivación debe permitir conservar el uso anterior del SDK en esas plataformas.

Tras reinicio:

```text
hora recuperada = hora estimada guardada
                 + (hora civil actual - hora civil guardada)
```

Esto supone continuidad del reloj civil durante el intervalo. Un desfase constante
se cancela en la resta, pero un cambio manual o corrección del reloj no.
Persistir una nueva pareja de anclas después de recuperar. Datos corruptos o tiempo
transcurrido negativo no constituyen una recuperación válida.
Si existía corrección en curso, reconstruir desde la hora efectivamente entregada
guardada y recuperar también el objetivo del ajuste. No aplicar al restaurar un
salto hacia atrás ni descartar silenciosamente la transición pendiente.

Primera referencia: establecerla directamente. Para una referencia ya utilizada,
aplicar corrección gradual, manteniendo avance del reloj y exponiendo estado de
corrección. Persistir lo necesario para recuperar la transición.
La velocidad de ajuste y el tratamiento de discrepancias grandes deben definirse
y validarse técnicamente antes de implementar esta parte.
Esto no reescribe timestamps antiguos ni garantiza timestamps únicos por operación.
No afirmar que evita pérdidas del protocolo actual.

## Integración con el código existente

| Archivo o componente | Trabajo previsto |
|---|---|
| `lib/dart_identity_sdk.dart` | Añadir timeConfig con valor activo por defecto a initializeIdentityDependencies y propagarlo. Inicializar/restaurar el manager tras AppPreferences y antes de reanudar la sesión. |
| `lib/src/services/login.dart` | Invocar synchronize antes de autenticar. El flujo de UI muestra advertencia/error según el resultado; el manager no abre diálogos. |
| `LicenceManagerSDK.identityUrl()` | Reutilizar la resolución del origen Identity para construir `/time`. |
| `lib/src/managers/time/time_manager.dart` | TimeManagerSDK autosuficiente: transporte, estimación, reloj y ciclo de vida encapsulados en la misma carpeta; modelos de resultado/calidad públicos. |
| `AppPreferences.global` | Persistir referencia en clave propia, por ejemplo dart_identity_sdk_time_reference, con formato versionado. |
| `lib/table_sync/table_sync_service.dart` | Etapa posterior: inyectar now del proveedor, conservando compatibilidad y reexports. No modificar en esta entrega. |
| `table_sync_core/lib/src/table_sync_service.dart` | Etapa posterior: reutilizar DateTime Function() now. No modificar en esta entrega. |
| `lib/src/managers/session_manager.dart` | Fuera de alcance: no modificar validación, renovación, expiración ni el reloj usado para evaluar tokens. |
| Exports públicos del SDK | Exponer la API temporal y sus estados de calidad sin exponer detalles de transporte. |
| Aplicaciones consumidoras | Etapa posterior: integrar timestamps de escrituras con el mismo proveedor. No bloquea la entrega del manager. |

No sustituir todos los DateTime.now del SDK: fechas de presentación, duraciones,
validación de tokens y timestamps de sincronización tienen responsabilidades distintas.

Inyectar el reloj solo en TableSyncService no corrige automáticamente los
timestamps que generan las aplicaciones al insertar o actualizar sus filas.

## Compatibilidad y errores

- Mantener el login y sus modelos actuales.
- El endpoint nuevo no exige cambios en `IdentitySessionResponse`.
- Detectar servidores antiguos sin ReceivedAtMS/SentAtMS. Esa muestra es inválida
  para este protocolo; no inventar t2/t3. Conservar una referencia anterior
  utilizable si existe; sin ella, devolver fallo de adquisición.
- Timeout, respuesta inválida o fallo de adquisición adicional no deben borrar
  una referencia anterior todavía utilizable.
- No reutilizar directamente un ancla de otro arranque: reconstruir según la
  política acordada. Una referencia de otro origen Identity debe revalidarse.
- Sin referencia utilizable, bloquear antes de autenticar; si está degradada,
  advertir y continuar. Mantener estas acciones fuera del manager.
- No perder capturas por falta de hora confiable. La fecha estimada debe
  distinguirse del mecanismo de entrega de pendientes.

## Pruebas

### Estimador aislado

- Offset positivo, negativo y cero.
- Latencia simétrica y asimétrica.
- Procesamiento lento entre t2 y t3.
- Timestamps iguales por resolución de milisegundos.
- Muestras atípicas, selección de menor latencia y ausencia de muestras válidas.
- Saltos de reloj durante la medición.
- Avance monotónico, envejecimiento y corrección de referencia.
- Reutilización sin red al cumplir el objetivo de incertidumbre.
- Candidata peor que la guardada, referencias incompatibles y terminación anticipada.
- Una muestra válida permite continuar con degradación; dos compatibles que
  cumplen el objetivo permiten terminar; una muestra sola no evita corroboración futura.
- Corrección gradual hacia atrás, persistencia de la transición y avance continuo.

Usar relojes controlados y transporte simulado para conocer el error verdadero.

### Transporte y persistencia

- Respuesta real con el envelope y mayúsculas publicados.
- Timeout, HTTP no exitoso, JSON inválido y campos ausentes.
- Resolución de URL por licencia.
- Referencia previa válida cuando falla la renovación.
- Serialización versionada, datos corruptos y cambios de origen.
- Rechazar almacenamiento de otro origen sin implementar cambio dinámico de servidor.
- Reapertura y reinicio con continuidad válida o inválida.
- Suspensión/reanudación en dispositivo real.
- Reinicio offline con hora civil continua y reconstrucción del ancla.
- enabled false: cero peticiones, cero restauración/uso y reloj local.
- Presupuesto global, una sola muestra válida, llamadas concurrentes y fallos
  repetidos sin tormenta de peticiones.
- Referencia utilizable conservada al fallar actualización en segundo plano.
- Apertura offline sin espera de red; apertura online con mejora asíncrona.
- Prioridad de validación tras reinicio y ausencia de consultas si la referencia
  del mismo arranque ya cumple el objetivo.
- Inicio simultáneo de login y actualización de fondo: una sola adquisición.
- Error de fondo sin cerrar sesión ni producir excepciones asíncronas sin manejar.
- Eventos repetidos de reconexión/primer plano sin bucles de consultas.
- Candidata validada frente a referencia recuperada con incertidumbre desconocida.
- clear() durante adquisición: la respuesta tardía no repuebla memoria ni almacenamiento.
- Persistencia y recuperación durante corrección gradual, con y sin reinicio.
- Operación offline a las 12, 24 y 48 horas; continuidad y error medidos por separado.
- Flujo prelogin: advertencia para degradación y ausencia de autenticación al fallar.

### Laboratorio y regresión

Comparar:

1. Reloj local actual.
2. Referencia obtenida de una sola muestra.
3. Referencia filtrada y anclada a reloj monotónico.

Como experimento del laboratorio, repetir los ocho casos temporales documentados en
`../sync_lab/scenarios/CLOCK_SKEW.md`, con datos creados antes y después de adquirir
la referencia. Añadir una jornada offline tras login y reapertura de la app.
La inyección experimental en el laboratorio no implica integrar todavía el reloj
en las escrituras ni en el wrapper de sincronización del SDK.

Ejecutar la suite completa y contrastar con
`functional-6e226fe76e46` (72 casos, 44 PASS y 28 FAIL).
Conservar los fallos independientes de la hora como evidencia; no cambiar sus
expectativas para declarar éxito de esta integración.

## Entregables y orden

1. Resolver adaptador Android y validación de continuidad del arranque.
2. Concretar modelos de calidad y algoritmo de corrección gradual.
3. Implementar estimador y transporte con pruebas.
4. Implementar reloj monotónico y persistencia con garantías por plataforma.
5. Exponer TimeManagerSDK e integrar initializeIdentityDependencies y el flujo prelogin.
6. Evaluar el reloj en laboratorio mediante adaptadores de prueba.
7. Ejecutar laboratorio, análisis estático y pruebas del SDK.
8. Documentar precisión observada, limitaciones y migración de consumidores.

Etapa posterior separada: conectar el reloj a sincronización y escrituras de
las aplicaciones. Esa integración no es condición para entregar TimeManagerSDK.

## Detalles técnicos pendientes de validar

- Adaptador Android e identificación fiable del arranque según versiones soportadas.
- Supuesto de deriva para estimar incertidumbre durante el trabajo offline.
- Velocidad de corrección gradual y criterio para discrepancias grandes.
- Valores iniciales configurables y política interna de espera entre reintentos.
- Ningún valor de calidad debe fabricar una garantía de precisión tras un reinicio.
- Mantener claramente separados disponibilidad, procedencia, calidad y último
  error de adquisición en el modelo de estado.

Estos detalles requieren pruebas. Las decisiones funcionales (Android, recuperación
por continuidad civil, activo por defecto y reglas del flujo de ingreso) ya están
acordadas.

## Fuera de alcance

La referencia temporal no resuelve por sí sola commits tardíos, pérdida de
ediciones durante HTTP, reintentos que sobrescriben cambios, atomicidad ni el
contrato de FullSync. Esos problemas conservan su inventario y sus pruebas.

Tampoco se promete un error fijo durante 48 horas sin mediciones del hardware.
El objetivo es verificar continuidad y caracterizar la deriva bajo condiciones
controladas y en Android real.

## Referencias

- `../sync_lab/scenarios/PLAN_REFERENCIA_TEMPORAL.md` — plan experimental previo.
  Este documento precisa la integración del SDK: adquisición separada del login
  y reutilización del endpoint `/time` ya disponible.
- `../identityservice/bootstrap/TIME_ENDPOINT.md` — contrato del endpoint.
- [NTPv4, RFC 5905](https://www.rfc-editor.org/rfc/rfc5905).
- [Hora de red en Android](https://source.android.com/docs/core/connect/time/network-time-detection).
