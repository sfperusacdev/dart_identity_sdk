## JUST PLAY SDK

El motor de sincronización Dart puro vive en `lib/table_sync/core/`, junto a
los adaptadores Flutter de `lib/table_sync/`. El SDK no depende del paquete
`table_sync_core`; ese paquete es una copia generada para el laboratorio.

Contrato de escritura local y confirmación: [pendientes](lib/table_sync/PENDING.md).

## Skill para publicar releases

Instala el skill desde el proyecto de la aplicación:

```bash
npx skills add sfperusacdev/dart_identity_sdk@publish-app-release
```

Luego puedes pedir al agente: “Publica una beta de Tareo”, “Publica una RC de
Tareo” o “Publica una versión estable de Tareo”.

El [skill](skills/publish-app-release/SKILL.md) guía la actualización de versión,
verificación, commit, compilación del APK firmado y publicación en GitHub.
Se instala para el agente, no automáticamente como parte de la dependencia Dart.

## Referencia temporal

`TimeManagerSDK` está activo por defecto mediante
`initializeIdentityDependencies(timeConfig: ...)`. Consulta `/time` antes del
login y recupera la referencia para trabajo offline en Android.

Guía, configuración, comportamiento degradado y límites de validación:
[TIME_MANAGER.md](TIME_MANAGER.md).

Para conservar el comportamiento anterior o usar otra plataforma:
`timeConfig: const TimeManagerConfig(enabled: false)`.

## Configuración Android

Para usar el SDK en Android, agrega estas declaraciones dentro del `<manifest>`
de la aplicación host:

```xml
<uses-permission android:name="shared_preferences.permission.WRITE_DATA" />
<uses-permission android:name="shared_preferences.permission.READ_DATA" />
<uses-permission android:name="android.permission.INTERNET" />
<uses-permission android:name="android.permission.REQUEST_INSTALL_PACKAGES" />
<uses-permission android:name="android.permission.READ_PHONE_STATE" />
<uses-permission android:name="android.permission.READ_PRIVILEGED_PHONE_STATE" />
<uses-permission android:name="android.permission.VIBRATE" />

<queries>
    <package android:name="com.sfperusac.manager" />
</queries>
<queries>
    <provider android:authorities="com.sfperusac.manager.licencias" />
</queries>
```
