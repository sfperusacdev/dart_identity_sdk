---
name: publish-app-release
description: Publica releases Android de aplicaciones Flutter que usan dart_identity_sdk. Usar cuando se solicite publicar una release, nueva versión, beta, RC o pre-release de Tareo u otra aplicación. Consulta GitHub, actualiza pubspec.yaml, verifica, crea el commit, compila el APK firmado y publica la release con sus notas y adjunto.
---

# Publicar una release de aplicación

Ejecutar en el repositorio de la aplicación solicitada, no en el repositorio
del SDK. Respetar las instrucciones locales del proyecto.

## Contrato de publicación

| Canal | `version` en pubspec.yaml | Tag y título GitHub | Estado |
| --- | --- | --- | --- |
| Beta | `X.Y.Z-beta.N` | `vX.Y.Z-beta.N` | Pre-release |
| RC | `X.Y.Z-rc.N` | `vX.Y.Z-rc.N` | Pre-release |
| Estable | `X.Y.Z` | `vX.Y.Z` | Estable |

- `X`, `Y`, `Z`: enteros no negativos sin ceros a la izquierda.
- `N`: entero positivo desde 1, sin ceros a la izquierda.
- Solo se aceptan los sufijos `beta` y `rc`, en minúsculas.
- No añadir `+build` a la versión.
- Para una misma base: beta < RC < estable. Las etapas son opcionales.
- El nombre del adjunto es `<name>_v<version>.apk`, tomando `name` y `version`
  del `pubspec.yaml` de la aplicación.
- El APK debe tener como versión la del pubspec, sin el prefijo `v`.
- Usar la firma y el mecanismo de código de versión Android del proyecto.
  No sustituirlos ni introducir otro mecanismo por cuenta propia.
- No publicar drafts ni tags inconsistentes con el estado de pre-release.
- No sobrescribir tags, releases o adjuntos ya publicados.

Ejemplos de adjuntos:

```text
tareo_app_v5.10.0-beta.1.apk
tareo_app_v5.10.0-rc.1.apk
tareo_app_v5.10.0.apk
```

## 1. Identificar aplicación y publicaciones

Leer `pubspec.yaml`, las instrucciones locales y los archivos de compilación.
Revisar:

```bash
git status --short --branch
git branch --show-current
git remote -v
gh repo view --json nameWithOwner,defaultBranchRef
git fetch origin --tags
gh api --paginate "repos/$REPO/releases?per_page=100"
```

Definir `REPO` a partir del remoto de la aplicación antes de usarlo.
Consultar también los tags remotos cuando sea necesario; pueden existir tags
sin una release. No decidir la última versión solo mediante `Latest`, la fecha
de publicación o el primer resultado: comparar versiones numéricamente y tener
en cuenta beta y RC. Excluir drafts al identificar publicaciones disponibles,
pero considerar sus tags ocupados.

Para Tareo, la configuración conocida es:

- Repositorio: `sfperusacdev/tareo_app`.
- Rama de publicación: `master`.
- Configuración Android: `android/app/build.gradle.kts`.

Verificar estos datos contra el proyecto actual. Para otras aplicaciones,
determinar la rama de publicación a partir de sus instrucciones; no asumir
que es `master` ni cambiar de rama con cambios locales sin resolver.

## 2. Determinar y actualizar la versión

Respetar una versión explícita del usuario. Si pide una pre-release sin indicar
beta o RC, preguntar el canal. Si hay varias bases posibles o no queda claro
si corresponde un incremento major, minor o patch, preguntar la versión base.
No convertir automáticamente “nueva release” en un incremento major o minor.

Para continuar un canal de una base definida, incrementar su mayor `N`
publicado. Al iniciar beta o RC, comenzar en 1 si ese tag no está ocupado.
Al pasar a estable, eliminar el sufijo de la base elegida.

Comprobar que el tag objetivo no existe como tag local, remoto o release,
incluidos drafts. No reutilizar un tag ocupado.

Editar únicamente el campo `version` del pubspec para este paso. Definir:

```bash
APP_NAME=tareo_app
VERSION=5.10.0-rc.1
TAG="v$VERSION"
```

Los valores anteriores son ejemplos: obtener los reales del pubspec actualizado.
No cambiar la versión de `dart_identity_sdk` ni otras dependencias salvo que
formen parte de la entrega solicitada.

## 3. Verificar y preparar notas

Determinar si la entrega debe generar aviso automatico. Si el usuario no lo
especifica, preguntar: “¿Con aviso automático o solo disponible para búsqueda
manual?”. No inferirlo del canal beta, RC o estable.

Escribir siempre un unico marcador en una linea independiente al final de las
notas, fuera de bloques de codigo:

```html
<!-- sark:notify-update=true -->
```

Para una publicacion sin aviso, usar:

```html
<!-- sark:notify-update=false -->
```

Validar antes de publicar que hay exactamente un marcador, con el nombre y
valor en minusculas y la sintaxis indicada. El API devuelve `notify_update:
false` si el marcador falta, es invalido o esta repetido.

Una release con aviso establece un umbral: los usuarios con versiones inferiores
reciben el aviso y se les ofrece la ultima release elegible, aunque las
posteriores sean silenciosas. Alcanzado el umbral, ese aviso deja de aplicarse.
Siempre se respeta la preferencia de incluir o no beta y RC.

```bash
flutter pub get
flutter analyze --no-pub
flutter test
git diff --check
```

Revisar cambios generados en lockfiles y registros de plugins. No incluir
automáticamente modificaciones ajenas a la entrega. Resolver regresiones de
la entrega; comunicar los fallos preexistentes y no presentar verificaciones
fallidas como exitosas.

Determinar el rango de cambios:

- Estable: desde la anterior release estable, incluyendo los cambios probados
  durante beta y RC.
- Beta/RC: desde la anterior publicación de la misma base, o desde la anterior
  estable si es la primera preliminar de esa base.
- Primera publicación sin referencia: revisar el historial pertinente.

Revisar `git log`, `git diff` y cambios locales destinados a la entrega.
Incluir versiones con commits pero sin release si pertenecen a ese rango.
No copiar notas antiguas ni atribuir cambios de otros servicios a la aplicación.

Guardar notas fuera del repositorio, preferentemente en
`/tmp/opencode/<app>_release_notes.md`. Redactarlas en español, con encabezados
`###` por área y listas de cambios comprobados y visibles para el usuario:

```markdown
### Sincronización
- Descripción concreta de la mejora o corrección.

### Android y dependencias
- Cambio relevante incluido en esta entrega.
```

Usar solo las secciones pertinentes. Para beta o RC, indicar brevemente que
es una versión preliminar.

## 4. Crear commit y compilar

Revisar y agregar explícitamente los archivos de la entrega:

```bash
git diff
git add <archivos-de-la-entrega>
git diff --cached
git commit -m "release: $APP_NAME $VERSION"
git rev-parse HEAD
flutter build apk --release
```

Usar el comando específico del proyecto si necesita flavors, entrypoints u
opciones adicionales. No reemplazar la firma existente ni exponer credenciales.

La salida estándar es:

```text
build/app/outputs/flutter-apk/app-release.apk
```

Preparar el adjunto:

```bash
APK="build/app/outputs/flutter-apk/${APP_NAME}_v${VERSION}.apk"
cp build/app/outputs/flutter-apk/app-release.apk "$APK"
sha256sum "$APK"
git status --short
```

Comprobar la versión real del APK mediante las herramientas Android disponibles
(por ejemplo, `apkanalyzer manifest version-name`) y su correspondencia con
`VERSION`. Revisar también el código Android generado: si impide actualizar
instalaciones existentes, informar el bloqueo y resolverlo con el responsable
del proyecto, sin añadir `+build` automáticamente.

El APK debe corresponder al commit de la entrega. Si se modifica código
después de compilar, crear el commit correspondiente y recompilar.

## 5. Subir y publicar

Guardar el SHA del commit compilado en `COMMIT` y la rama de publicación en
`BRANCH`. Subir esa rama sin forzar:

```bash
git push origin "$BRANCH"
```

Verificar que el commit compilado está en el remoto. Publicar apuntando al SHA
exacto, no a una rama que pueda avanzar durante la publicación.

Estable:

```bash
gh release create "$TAG" "$APK" \
  --repo "$REPO" \
  --target "$COMMIT" \
  --title "$TAG" \
  --notes-file "$NOTES" \
  --latest
```

Beta o RC:

```bash
gh release create "$TAG" "$APK" \
  --repo "$REPO" \
  --target "$COMMIT" \
  --title "$TAG" \
  --notes-file "$NOTES" \
  --prerelease \
  --latest=false
```

`NOTES` debe apuntar al archivo preparado. Si se solicita publicar una estable
de mantenimiento inferior a la estable actual, aclarar si debe cambiar `Latest`
antes de usar `--latest`.

## 6. Verificar y comunicar

```bash
gh release view "$TAG" \
  --repo "$REPO" \
  --json name,tagName,body,assets,url,isDraft,isPrerelease,targetCommitish
```

Verificar:

- Tag y título exactos, asociados al commit compilado.
- `isDraft: false`.
- `isPrerelease` coherente con el canal.
- APK adjunto con el nombre y tamaño esperados.
- Notas de la entrega en español.
- Un unico marcador `sark:notify-update` con el valor acordado.
- Las preliminares no reemplazan la estable como Latest.

Informar versión, canal, commit, verificaciones realizadas, nombre del APK
y enlace a la release. Si falla algún paso, indicar qué se completó y qué
queda pendiente; no recrear ni sobrescribir una publicación parcialmente
realizada sin revisar primero su estado.
