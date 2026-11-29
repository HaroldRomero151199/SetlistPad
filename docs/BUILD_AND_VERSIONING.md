# 🚀 Guía Rápida: Versionar y Generar para Play Store (AAB)

Guía directa y sin complicaciones para cambiar la versión y generar el archivo **AAB** listo para subir a Google Play Store.

---

## 📌 Paso 1: Cambiar el número de versión

Abre el archivo [`pubspec.yaml`](../pubspec.yaml) y busca la línea `version:` (alrededor de la línea 19):

```yaml
version: 1.0.0+1
```

### ¿Cómo funciona?
- **Lo que ve el usuario:** `1.0.0` (Versión visual en la tienda).
- **Lo que exige Google Play:** El número después del `+` (código de versión interno).

> ⚠️ **Regla de oro de Google Play:**  
> Cada vez que vayas a subir una actualización a la Play Store, **el número después del `+` debe aumentar** (1, 2, 3, 4...). Si no lo aumentas, Google rechazará el archivo.

**Ejemplo para tu siguiente actualización:**
```yaml
version: 1.0.1+2
```

---

## 📌 Paso 2: Generar el archivo para Google Play (AAB)

Google Play ya no pide archivos APK, pide **AAB** (*Android App Bundle*).

Abre tu terminal en la carpeta del proyecto y ejecuta estos comandos:

```bash
# 1. Asegurar dependencias y traducciones
flutter pub get
flutter gen-l10n

# 2. Compilar el archivo AAB para la Play Store
flutter build appbundle --release
```

---

## 📌 Paso 3: ¿Dónde está el archivo generado?

Cuando el comando termine con éxito, tu archivo listo para subir estará en:

```text
build/app/outputs/bundle/release/app-release.aab
```

Ese archivo **`app-release.aab`** es el que arrastras y sueltas en **Google Play Console** (en Producción o Pruebas Internas).

---

## 💡 Extra: Si quieres un APK normal para probar en tu celular

Si solo quieres instalarlo directamente en tu teléfono para probar antes de subirlo:

```bash
# Generar APK
flutter build apk --release
```

- **Ubicación del APK:** `build/app/outputs/flutter-apk/app-release.apk`
- **Instalarlo por cable USB con ADB:**
  ```bash
  adb install build/app/outputs/flutter-apk/app-release.apk
  ```
