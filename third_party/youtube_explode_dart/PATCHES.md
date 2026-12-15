# Parches locales sobre youtube_explode_dart 3.1.0

Copia de https://pub.dev/packages/youtube_explode_dart 3.1.0 (sin `test/` ni
`example/`), usada vía `dependency_overrides` en `pubspec.yaml`.

## 1. Búsqueda falla con `NoSuchMethodError: getT` (dic 2026)

`lib/src/reverse_engineering/pages/search_page.dart`: YouTube ahora manda
`viewCountText` como `runs` en vez de `simpleText`. El código llama a la
extensión `getT` sobre un elemento `dynamic`, y en Dart las extensiones no
se resuelven en `dynamic`. Se castea el elemento a `Map?`.
Marcado con `PATCH happy-tesla`.

## Cómo quitar esta copia

Cuando upstream publique una versión con el arreglo: borrar el override de
`pubspec.yaml`, subir la versión de `youtube_explode_dart` y borrar esta carpeta.

## 2. Búsqueda falla con `FormatException` en la fecha (dic 2026)

`lib/src/extensions/helpers_extension.dart` (`toDateTime`): textos como
"Streamed 3 years ago" con espacios duros (NBSP) rompían el `int.parse` y
tumbaban toda la búsqueda. Ahora divide por cualquier espacio, salta las
palabras previas al número y devuelve `null` si no entiende la fecha.
Marcado con `PATCH happy-tesla`.

## 3. Las playlists devuelven 0 videos (dic 2026)

`lib/src/reverse_engineering/pages/playlist_page.dart`: YouTube ahora manda
cada video de la playlist como `lockupViewModel` (antes
`playlistVideoRenderer`). Se agregó `_fromLockup`, que lo traduce al formato
viejo, y se aceptan los `lockupViewModel` dentro de `itemSectionRenderer`.
Marcado con `PATCH happy-tesla`.

## 4. Portada original de las playlists (dic 2026)

`playlist_page.dart` lee `heroImage` del encabezado (la portada que muestra
YouTube, personalizada si el dueño subió una) y `PlaylistClient.getWithCover`
la devuelve junto con la playlist. Marcado con `PATCH happy-tesla`.

## 5. Videos de un canal sin título ni duración (dic 2026)

`channel_upload_page.dart`: en el formato `lockupViewModel` nuevo, el título,
la duración, la miniatura y el id cambiaron de lugar. Se leen de las rutas
nuevas y quedan las viejas de respaldo. Marcado con `PATCH happy-tesla`.
