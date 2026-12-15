# Cómo publicar versiones de Aura Music

Guía para sacar una versión nueva de la app y que les llegue sola a los
usuarios. Está pensada para leerla meses después sin acordarse de nada.

---

## 1. ¿Qué hace todo esto?

```
Tú subes una etiqueta (v1.2.0)
        │
        ▼
GitHub Actions: prueba → compila el APK → lo firma → crea la release
        │
        ▼
https://github.com/Alejandrom199/aura-music/releases  (APK descargable)
        │
        ▼
La app, al abrirse, revisa esa página → "Versión 1.2.0 disponible"
        │
        ▼
El usuario toca "Actualizar" → baja el APK → Android pide confirmar → listo
```

## 2. ¿Por qué se hace así?

| Pieza | Para qué sirve | Qué pasa si no está |
|---|---|---|
| **Repo público** | La app lee las releases sin contraseña. | Con un repo privado la app no podría revisar si hay versión nueva (tendría que llevar un token adentro, y cualquiera podría sacarlo del APK). |
| **Etiqueta `vX.Y.Z`** | Marca "esta es una versión" y le pone número. La app compara ese número con el instalado. | Sin etiqueta no se crea release; con un número igual o menor, la app no la ofrece. |
| **GitHub Actions** (`.github/workflows/release.yml`) | Compila siempre igual, en una máquina limpia, y corre las pruebas antes. | Habría que compilar a mano en tu PC y subir el APK a mano cada vez. |
| **Llave de firma** (`android/release.jks`) | Android solo deja instalar una versión encima de otra si las dos están firmadas con **la misma llave**. | Cada usuario tendría que desinstalar la app (y perder sus datos) para instalar la nueva. |
| **Secretos de GitHub** | Le pasan a GitHub la llave y el `.env` sin que queden en el código público. | El workflow falla en el paso "Llave de firma" o "Archivo .env". |
| **Aviso en la app** (`lib/presentation/widgets/app_update_prompt.dart`) | Los usuarios se enteran solos de la versión nueva. | Tendrías que avisarle a cada uno por WhatsApp. |

**Lo más importante de todo:** `android/release.jks` y su contraseña. Si se
pierden, ya no se puede firmar con la misma llave y todos tendrían que
desinstalar. Guarda una copia fuera de la PC (Drive, USB).

---

## 3. Primera vez (configuración, YA HECHA el 2026-12-15)

Esto se hace una sola vez. Queda anotado por si cambias de PC o hay que
rehacerlo.

1. **Iniciar sesión en GitHub en la PC**
   ```powershell
   gh auth login
   ```
2. **Crear el repo público y subir el código**
   ```powershell
   gh repo create aura-music --public --source . --remote origin --push
   ```
3. **Crear la llave de firma** (`keytool` viene con Android Studio; no está
   en el PATH, por eso la ruta completa):
   ```powershell
   & "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe" -genkey -v -keystore android\release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias aura
   ```
4. **Crear `android\key.properties`** (sirve para firmar también desde la PC;
   Git lo ignora, nunca se sube):
   ```properties
   storeFile=release.jks
   storePassword=TU_CONTRASEÑA
   keyAlias=aura
   keyPassword=TU_CONTRASEÑA
   ```
5. **Cargar los 5 secretos en GitHub** (cada comando pide el valor sin
   mostrarlo):
   ```powershell
   gh secret set KEYSTORE_PASSWORD -R Alejandrom199/aura-music
   ```
   ```powershell
   gh secret set KEY_PASSWORD -R Alejandrom199/aura-music
   ```
   ```powershell
   gh secret set KEY_ALIAS -R Alejandrom199/aura-music --body aura
   ```
   ```powershell
   [Convert]::ToBase64String([IO.File]::ReadAllBytes("android\release.jks")) | gh secret set KEYSTORE_BASE64 -R Alejandrom199/aura-music
   ```
   ```powershell
   Get-Content .env -Raw | gh secret set ENV_FILE -R Alejandrom199/aura-music
   ```
   Para revisar que estén los 5:
   ```powershell
   gh secret list -R Alejandrom199/aura-music
   ```
6. **Instalar en los teléfonos el APK de la primera release** (`v1.0.2`; la `v1.0.1` falló al compilar y quedó sin APK).
   Las versiones viejas (las compiladas antes de esto) no tienen el aviso
   de actualización ni la llave nueva: hay que desinstalarlas e instalar
   esta una sola vez. De ahí en adelante, se actualiza solo.

---

## 4. Cada versión nueva (lo de siempre)

1. **Probar** que todo funcione:
   ```powershell
   flutter test
   ```
2. **Subir los cambios** a `main`:
   ```powershell
   git add -A
   ```
   ```powershell
   git commit -m "Lo que cambió"
   ```
   ```powershell
   git push
   ```
3. **Elegir el número nuevo.** Tiene que ser MAYOR que el último (míralo en
   la página de releases):
   - arreglo pequeño: `v1.0.2` → `v1.0.3`
   - funciones nuevas: `v1.0.3` → `v1.1.0`
   - cambio grande: `v1.1.0` → `v2.0.0`
4. **Crear y subir la etiqueta:**
   ```powershell
   git tag v1.0.3
   ```
   ```powershell
   git push origin v1.0.3
   ```
5. **Esperar** de 5 a 10 minutos. Para verlo desde la terminal:
   ```powershell
   gh run list -R Alejandrom199/aura-music --limit 3
   ```
   O en https://github.com/Alejandrom199/aura-music/actions
6. **Listo.** La release aparece en
   https://github.com/Alejandrom199/aura-music/releases con el APK. Los
   usuarios ven el aviso la próxima vez que abran la app.

No hace falta cambiar la versión en `pubspec.yaml`: la etiqueta manda.

---

## 5. Si algo falla

| Síntoma | Causa | Qué hacer |
|---|---|---|
| Falla "Compilar APK" con `429 Too Many Requests` | El servidor de librerías (Maven) limitó las descargas un rato. No es culpa del código. | Reintentar: `gh run rerun <id> -R Alejandrom199/aura-music --failed` (el id sale en `gh run list`). |
| Falla "Llave de firma" o "Archivo .env" | Falta un secreto o está vacío. | `gh secret list -R Alejandrom199/aura-music` y volver a cargar el que falte (paso 3.5). |
| Falla "flutter test" | Una prueba no pasa. | Correr `flutter test` en la PC, arreglar, subir y sacar una etiqueta nueva. |
| La app no avisa de la versión nueva | El número no es mayor que el instalado, la release es borrador, o la app instalada es de antes de la v1.0.2. | Revisar el número de la etiqueta; reinstalar desde la release una vez. |
| "La app no se instaló" al actualizar | El APK nuevo está firmado con otra llave. | Usar siempre la misma `release.jks`. Si se perdió, no hay arreglo: desinstalar e instalar. |
| Me equivoqué de etiqueta | — | Borrarla: `git push origin --delete v1.0.2`, `git tag -d v1.0.2`, y borrar la release en GitHub. |

---

## 6. Quién puede hacer cambios

El repo es público: cualquiera puede **ver** y copiar el código, pero solo tú
y los **colaboradores** pueden subir cambios o sacar versiones.

- **Agregar un ayudante:** https://github.com/Alejandrom199/aura-music/settings/access
  → *Add people* → su usuario de GitHub. Le llega una invitación por correo.
- **Quitar a alguien:** en la misma página.
- Los que no son colaboradores solo pueden proponer cambios (*pull request*);
  tú decides si se aceptan.
- Opcional, para que nadie suba directo a `main` sin revisión:
  *Settings → Branches → Add rule* para `main` con "Require a pull request".

## 7. Archivos que NUNCA se suben

Ya están en `.gitignore`; no hay que hacer nada, pero conviene saberlo:

- `.env` (claves de Supabase)
- `android/release.jks` y `android/key.properties` (la llave de firma)
- `build/`, `.dart_tool/` (se generan al compilar)
