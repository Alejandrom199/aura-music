# Releases y actualizaciones de Aura Music

Cada versión nueva se publica en **GitHub Releases** con su APK. Al abrir la
app, Aura revisa la última release y, si es más nueva que la instalada,
ofrece bajarla e instalarla (Android siempre pide confirmar la instalación).

## Publicar una versión

```powershell
git tag v1.1.0
git push origin v1.1.0
```

El workflow `.github/workflows/release.yml` corre las pruebas, compila el APK
firmado y crea la release `Aura Music 1.1.0` con notas automáticas. La
versión de la app es la de la etiqueta (no hace falta tocar `pubspec.yaml`).

Regla: la etiqueta siempre tiene que ser MAYOR que la anterior
(`v1.1.0` → `v1.2.0`), si no, la app no la ofrece.

## Configuración (una sola vez)

### 1. Llave de firma

Todas las versiones tienen que firmarse con **la misma llave**; si no,
Android no deja instalar la nueva encima de la vieja. Créala una vez y
**guárdala bien** (si se pierde, los usuarios tendrán que desinstalar y
volver a instalar):

```powershell
keytool -genkey -v -keystore android\release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias aura
```

Crea `android\key.properties` (no se sube a GitHub):

```properties
storeFile=release.jks
storePassword=LA_CONTRASEÑA
keyAlias=aura
keyPassword=LA_CONTRASEÑA
```

Con eso, `flutter build apk --release` en tu PC también firma con la llave real.

### 2. Secretos en GitHub

En el repo: **Settings → Secrets and variables → Actions → New repository secret**.

| Secreto | Valor |
|---|---|
| `KEYSTORE_BASE64` | el `.jks` en base64 (comando abajo) |
| `KEYSTORE_PASSWORD` | contraseña del keystore |
| `KEY_ALIAS` | `aura` |
| `KEY_PASSWORD` | contraseña de la llave |
| `ENV_FILE` | el contenido completo de tu `.env` |

Para sacar el base64 del keystore:

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("android\release.jks")) | Set-Clipboard
```

## Quién puede hacer commits

En un repo público cualquiera puede **ver** y copiar (fork) el código, pero
solo tú y los **colaboradores** pueden subir cambios. Para agregar a alguien:
**Settings → Collaborators → Add people**. Los demás solo pueden proponer
cambios con un pull request, que tú decides si aceptas.

Opcional: en **Settings → Branches** protege `main` para que todo cambio
entre por pull request con revisión.
