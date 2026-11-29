# TimeManagerSDK

Referencia horaria independiente del login, activa por defecto en Android.

La API exportada contiene únicamente TimeManagerSDK, TimeManagerConfig,
TimeReferenceStatus, TimeReferenceQuality y TimeReferenceResult.
Todo el módulo está agrupado en lib/src/managers/time/. El motor y los adaptadores
no se reexportan.
Las pruebas importan esos archivos internos directamente; no hay métodos públicos
de prueba en el manager. En Dart, src es una convención de API interna, no una
barrera que impida imports explícitos.

TimeManagerSDK no importa widgets ni implementa WidgetsBindingObserver.
La integración Flutter está en time_runtime.dart, con un observador privado,
y el canal Android en android_environment.dart. La inicialización pública sigue
delegando en esa integración automáticamente; esto no convierte al SDK completo
en un paquete independiente de Flutter.

```dart
await initializeIdentityDependencies(
  appID: 'app',
  appName: 'Aplicación',
  logPort: 30069,
  timeConfig: const TimeManagerConfig(
    enabled: true,
    sampleCount: 5,
    acquisitionTimeout: Duration(seconds: 30),
    highLatencyThreshold: Duration(milliseconds: 500),
    targetUncertainty: Duration(milliseconds: 100),
  ),
);

final utc = TimeManagerSDK.now();
final epoch = TimeManagerSDK.nowMilliseconds();
final status = TimeManagerSDK.status;
```

Omitir timeConfig equivale a los valores anteriores. Para conservar el reloj local
y desactivar completamente la funcionalidad:

```dart
timeConfig: const TimeManagerConfig(enabled: false),
```

Desactivado no restaura ni consulta. now() devuelve la hora local expresada en UTC.
Con la funcionalidad activa y sin referencia utilizable, now() lanza StateError.
No se habilita automáticamente una implementación alternativa en otras plataformas.

## Adquisición y login

`LoginService.login` llama `TimeManagerSDK.synchronize()` antes de autenticar.
Una referencia corroborada que cumple el objetivo se reutiliza sin HTTP.
Sin referencia utilizable se lanza un error antes de enviar credenciales.

Una referencia degradada permite continuar. El formulario de login del SDK
muestra una advertencia mediante `onTimeWarning`; consumidores de LoginService
con UI propia pueden proporcionar ese callback. El manager no muestra diálogos.
Llamadas directas a SessionManagerSDK.login son de bajo nivel y no pasan por
la coordinación de LoginService.

El endpoint se resuelve desde LicenceManagerSDK.identityUrl(), usando /time.
Se requieren ReceivedAtMS/SentAtMS y el envelope success/data. No se modifica
el contrato de sesión.

## Algoritmo y parámetros internos

- Hasta cinco muestras dentro del presupuesto total; cada petición espera como
  máximo cinco segundos o el tiempo restante.
- Una válida permite trabajar con calidad degradada.
- Dos compatibles pueden finalizar anticipadamente si cumplen el objetivo.
- La selección favorece un conjunto compatible mayoritario, y dentro de él
  menor latencia. Una mayoría no implica inmunidad a sesgos sistemáticos.
- Comparación con la referencia anterior al mismo instante; no se reemplaza por
  una peor. Una contradicción no resuelta conserva la anterior e informa error.
- Incertidumbre inicial: mitad del RTT descontando procesamiento, más 2 ms por
  cuantización/medición. Es una estimación bajo supuestos, no una garantía de UTC.
- Se rechazan saltos de reloj civil superiores a 10 ms respecto al intervalo
  monotónico durante una muestra; tolerancia de latencia negativa de 2 ms.
- Deriva presupuestada: 50 ppm. Debe caracterizarse en dispositivos reales.
- Corrección gradual: 5% de la velocidad del reloj; avance a 0,95x o 1,05x.
  Corregir un segundo lleva aproximadamente veinte segundos. Diferencias grandes
  tardarán proporcionalmente más y quedan visibles en uncertainty/correcting.
- La incertidumbre incluye el ajuste pendiente; no se anuncia precisión del
  objetivo mientras la hora entregada todavía se aleja de él.

## Persistencia y Android

SharedPreferences mediante AppPreferences.global, clave
`dart_identity_sdk_time_reference`, JSON versión 1.

`system_clock` proporciona CLOCK_BOOTTIME en Android: lectura síncrona que incluye
suspensión. El pequeño plugin Android consulta Settings.Global.BOOT_COUNT
(Android 7+); si no está disponible, intenta boot_id del kernel. Si ninguno puede
leerse, nunca presume continuidad del arranque: recupera usando hora civil y
marca incertidumbre desconocida.

Mismo arranque: restauración monotónica, incluso si cambia la hora civil.
Nuevo arranque: reconstrucción con la diferencia de horas civiles guardada/actual,
bajo la suposición acordada de que ese reloj conserva continuidad.
Se recupera también el ajuste gradual pendiente.

El SDK incorpora ahora un plugin Android: los consumidores deben reconstruir
la aplicación, no basta hot reload, para registrar el canal de boot count.

## Actualización en segundo plano

Restaurar no espera red. Mientras la app está activa, se evalúa la referencia al
inicio, al volver a primer plano y una vez por minuto. Si necesita mejora se
consulta /time; la petición real determina accesibilidad (no se usa una comprobación
DNS ajena a Identity).

Los intentos automáticos se separan al menos un minuto, no se ejecutan mientras
la app está pausada y se comparten con una adquisición explícita concurrente.
Una llamada explícita al pulsar Ingresar puede reintentar sin esperar ese minuto.
No hay servicio Android permanente ni ejecución garantizada con la app cerrada.
Un error de fondo se registra y conserva la referencia, sin cerrar sesiones.

`clear()` borra la referencia e invalida respuestas pendientes; detiene el timer
automático. Otra llamada explícita o una nueva oportunidad de ciclo de vida puede
adquirir una referencia nueva. No borra sesión ni cambia configuración.

## Estado público

`status` expone quality, uncertaintyMilliseconds, latencyMilliseconds, age,
corroborated, recovered, correcting, lastError y source.
La antigüedad real y la incertidumbre pueden ser desconocidas tras recuperación
civil; se representan como null, no como cero.

`synchronize()` devuelve `TimeReferenceResult` con status, queried y canContinue.
Un error de renovación puede coexistir con un reloj disponible.

## Alcance de la entrega

No se conecta todavía este reloj al motor de sincronización ni a escrituras de
las aplicaciones. No se modifica SessionManagerSDK ni el reloj utilizado para
validar o renovar JWT. La adquisición prelogin permanece en LoginService,
independiente de las reglas de autenticación.

Las pruebas simulan 12, 24 y 48 horas sin conexión, suspensión, reinicios, red
asimétrica, cambios de hora, fallos, cancelación y corrección gradual.
No sustituyen pruebas físicas de deriva/suspensión en Android. No hay caducidad
automática al alcanzar 48 horas.

## Verificación de la entrega

```sh
flutter test --no-pub
```

Resultado: 32 pruebas aprobadas; 26 corresponden a referencia temporal.
El análisis estático dirigido a los archivos modificados pasó sin incidencias.
El plugin se compiló desde example/android con:

```sh
./gradlew :dart_identity_sdk:compileDebugJavaWithJavac
```

Se requiere JDK configurado. No había dispositivo Android conectado durante esta
validación; no se declara comprobado el comportamiento físico de suspensión,
reinicio ni deriva. Requiere prueba en los equipos objetivo antes de publicarlo.
