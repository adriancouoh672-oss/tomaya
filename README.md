# TomaYa · Tus medicamentos, a tiempo

App móvil Android (Flutter + Supabase) que recuerda a cada persona la hora de tomar sus medicamentos, registra cada toma con un toque, avisa cuando se están acabando las pastillas y genera un historial de cumplimiento para mostrar al médico.

**Proyecto final · Desarrollo de aplicaciones móviles · Modalidad A (proyecto nuevo)**

| Integrante | Rol principal |
| --- | --- |
| _(nombre)_ | Líder · análisis y documentación |
| _(nombre)_ | Interfaz (pantallas, tema, navegación) |
| _(nombre)_ | Lógica y servicios (notificaciones, agenda, historial) |
| _(nombre)_ | Base de datos, seguridad y pruebas |

---

## Funciones del MVP

1. Registro e inicio de sesión (Supabase Auth, correo y contraseña).
2. Alta, edición, pausa y eliminación de medicamentos: nombre, dosis, pastillas por toma, horas, existencias, fechas y **foto de la caja** (cámara).
3. **Recordatorio local** a la hora exacta, con botones *Tomado* y *Posponer 10 min* (funciona sin internet y con la app cerrada).
4. Agenda de **Hoy**: tomas pendientes, tomadas y omitidas, con progreso del día.
5. **Aviso de existencias** cuando quedan pastillas para 3 días o menos.
6. **Historial** de 7 o 30 días con % de cumplimiento por día y por medicamento.

## Tecnologías

| Componente | Uso |
| --- | --- |
| Flutter 3.24+ / Dart 3.3+ | Interfaz, navegación, validaciones, APK |
| Supabase Auth | Cuentas de usuario |
| Supabase Postgres + RLS | Medicamentos y tomas; cada usuario solo ve lo suyo |
| Supabase Storage (privado) | Fotos de las cajas |
| flutter_local_notifications + timezone | Recordatorios programados en el teléfono |
| image_picker | Foto con la cámara |

## Estructura

```
lib/
  main.dart                  arranque, sesión y tema
  config/env.dart            URL y clave pública de Supabase (desde env.json)
  theme/app_theme.dart       colores, tipografía y tarjeta base
  models/                    Medicamento, Toma, TomaDelDia
  services/                  auth, medicamentos, tomas, notificaciones, estado
  screens/                   login, hoy, medicamentos, formulario, historial
  widgets/estados.dart       vacío, error y mensajes
  utils/                     fechas, validadores, mensajes de error
supabase/schema.sql          tablas, validaciones, RLS y bucket de fotos
android_config/              cambios para el proyecto Android
docs/                        propuesta, análisis y diseño, datos, pruebas, plan
test/agenda_test.dart        pruebas unitarias de la lógica
```

---

## Cómo ejecutar el proyecto (paso a paso)

### 1. Requisitos
- Flutter instalado (`flutter doctor` sin errores en *Android toolchain*).
- Un teléfono Android con *Depuración USB* activada, o un emulador.
- Cuenta gratuita en <https://supabase.com>.

### 2. Crear el proyecto en Supabase
1. *New project* → nombre `tomaya`, región más cercana.
2. **SQL Editor → New query** → pega todo `supabase/schema.sql` → **Run**.
3. **Authentication → Sign In / Providers → Email**: para la demostración en clase desactiven *Confirm email* (así la cuenta entra al registrarse). Si lo dejan activo, la app pide confirmar el correo.
4. **Project Settings → API**: copien *Project URL* y la clave **anon public**. **Nunca** usen la clave `service_role` en la app.

### 3. Configurar las claves
Copien `env.example.json` como `env.json` y peguen sus valores. `env.json` está en `.gitignore`: no se sube.

### 4. Generar las carpetas de plataforma
En la carpeta del proyecto:

```bash
flutter create --org com.tomaya --project-name tomaya --platforms android .
```

Esto crea `android/` sin tocar `lib/`. Después **borren `test/widget_test.dart`** (lo genera Flutter y no aplica).

### 5. Configurar Android
- `android_config/AndroidManifest_agregar.xml` → copien permisos y receptores en `android/app/src/main/AndroidManifest.xml`.
- `android_config/build_gradle_cambios.md` → cambios en `android/app/build.gradle.kts` (desugaring y firma).

### 6. Instalar dependencias, ícono y ejecutar

```bash
flutter pub get
dart run flutter_launcher_icons
flutter test
flutter run --dart-define-from-file=env.json
```

### 7. Generar el APK firmado
Crear la clave **una sola vez** (guárdenla fuera del repositorio; si se pierde no se puede actualizar la app):

```bash
keytool -genkey -v -keystore C:/Users/TU_USUARIO/tomaya-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias tomaya
```

Crear `android/key.properties` (ver `android_config/build_gradle_cambios.md`) y compilar:

```bash
flutter build apk --release --dart-define-from-file=env.json
```

El archivo queda en `build/app/outputs/flutter-apk/app-release.apk`. Cópienlo al teléfono e instálenlo (Android pedirá permitir la instalación desde esa fuente solo para ese archivo).

---

## Seguridad
- Políticas **RLS** en `medicamentos`, `tomas` y en el bucket de fotos: cada usuario solo puede leer y modificar sus registros, aunque alguien altere la app.
- Validaciones duplicadas: en el formulario (Flutter) y como `CHECK` en la base de datos.
- Bucket de fotos **privado**, máximo 2 MB, solo JPG/PNG; se ven con enlaces temporales de 1 hora.
- Sin secretos en el repositorio: `env.json`, `key.properties` y `*.jks` están en `.gitignore`.

## Fuera del alcance (siguiente versión)
Sincronización sin internet de las tomas (hoy se muestra error y no se confirma), cuidadores que reciben avisos, frecuencias "cada X horas" o días específicos, exportar el historial a PDF, versión iOS.

## Flujo de trabajo en GitHub
Ramas `feature/<función>` → Pull Request → revisión de otro integrante → merge a `main`. Detalle en `docs/05_plan_y_colaboracion.md`.
