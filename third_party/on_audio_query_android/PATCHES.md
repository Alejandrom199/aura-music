# Parches de happy-tesla sobre on_audio_query_android 1.1.0

El paquete publicado no compila con el Android Gradle Plugin actual. Esta
copia (usada vía `dependency_overrides` en pubspec.yaml) tiene, en
`android/build.gradle`:

1. `namespace 'com.lucasjosino.on_audio_query'` (AGP 8+ lo exige).
2. `compileOptions` y `kotlinOptions.jvmTarget` en Java 17, igual que la app
   (si no, Kotlin y Java compilan con versiones distintas y falla).

Quitar esta copia cuando upstream publique una versión que compile.
