# 3. Datos y seguridad · TomaYa

## 3.1 Modelo de datos

```mermaid
erDiagram
    AUTH_USERS ||--o{ MEDICAMENTOS : "tiene"
    AUTH_USERS ||--o{ TOMAS : "registra"
    MEDICAMENTOS ||--o{ TOMAS : "se confirma en"
    MEDICAMENTOS {
        uuid id PK
        uuid user_id FK
        text nombre "1-80 caracteres"
        text tipo "pastilla, capsula, jarabe, gotas, inyeccion, crema, inhalador, sobre, otro"
        text unidad "pza, ml, gotas... 1-20"
        numeric unidades_por_toma "0.01-1000"
        text dosis "concentracion opcional, max 40"
        text frecuencia "diaria, intervalo, dias_semana, cada_n_dias, necesidad"
        int intervalo_horas "1,2,3,4,6,8,12,24"
        int_array dias_semana "1=lun ... 7=dom"
        int cada_n_dias "2-30"
        text_array horas "0-24, formato HH:mm"
        numeric existencias "opcional, 0-99999"
        date fecha_inicio
        date fecha_fin "opcional, >= inicio"
        text foto_path "ruta en Storage"
        text notas "max 200"
        bool activo
    }
    TOMAS {
        uuid id PK
        uuid user_id FK
        uuid medicamento_id FK
        date fecha
        text hora_programada "HH:mm"
        timestamptz registrada_en
    }
```

- `tomas` tiene índice único `(medicamento_id, fecha, hora_programada)`: una toma no se puede registrar dos veces.
- Las tomas **omitidas no se guardan**: se calculan comparando las horas programadas con las tomas confirmadas.
- Al borrar un medicamento se borran sus tomas (`on delete cascade`).

- Una regla (`medicamentos_frecuencia_coherente`) exige los campos de cada frecuencia: por ejemplo, *días de la semana* sin días elegidos se rechaza, y solo *según necesidad* puede no tener horas.

Script reproducible: `supabase/schema.sql` (se puede ejecutar varias veces; actualiza sin borrar datos). Los cambios por versión están en `supabase/migracion_02_tipos.sql` y `supabase/migracion_03_frecuencias.sql`.

## 3.2 Quién puede ver qué

| Dato | Dónde se guarda | Quién lo ve |
| --- | --- | --- |
| Correo y contraseña | Supabase Auth (contraseña cifrada) | Solo el usuario |
| Medicamentos y tomas | Postgres con RLS | Solo el dueño (`user_id = auth.uid()`) |
| Foto de la caja | Bucket privado `fotos-medicamentos/<user_id>/` | Solo el dueño, con enlace temporal de 1 h |
| Recordatorios programados | Sistema Android del teléfono | Solo ese teléfono |
| Copia local y cola de tomas sin conexión | Almacenamiento privado de la app (shared_preferences), separado por usuario | Solo esa cuenta en ese teléfono; se borra al desinstalar |
| Reporte PDF | Se genera en el teléfono y solo sale si el usuario lo comparte | Quien el usuario elija |

## 3.3 Políticas RLS

| Tabla | select | insert | update | delete |
| --- | --- | --- | --- | --- |
| medicamentos | propios | `user_id = auth.uid()` | propios | propios |
| tomas | propias | propias **y** el medicamento debe ser del mismo usuario | propias | propias |
| storage.objects (bucket fotos) | carpeta propia | carpeta propia | carpeta propia | carpeta propia |

Usuarios sin sesión (`anon`): sin acceso. Probado con dos cuentas en PostgreSQL con las mismas políticas (B ve 0 registros de A y no puede modificarlos ni registrar tomas en sus medicamentos) y en la app con dos cuentas reales (ver `04_pruebas.md`, P09–P10).

## 3.4 Permisos del teléfono

| Permiso | Para qué | Si se niega |
| --- | --- | --- |
| Notificaciones (`POST_NOTIFICATIONS`) | Mostrar los recordatorios | La app avisa que no podrá recordar y explica cómo activarlo |
| Alarmas exactas (`USE_EXACT_ALARM`) | Que el aviso llegue a la hora precisa | Se usa modo aproximado |
| Reinicio (`RECEIVE_BOOT_COMPLETED`) | Reprogramar avisos al encender el teléfono | — |
| Internet | Comunicarse con Supabase | — |
| Cámara | No se declara: `image_picker` abre la app de cámara del sistema solo cuando el usuario toca "Cámara" | — |

## 3.5 Secretos y configuración

- La app solo contiene la clave **anon** (pública por diseño; la protección real es RLS). Se pasa al compilar con `--dart-define-from-file=env.json`.
- `env.json`, `android/key.properties` y `*.jks` están en `.gitignore`.
- Nunca se usa la clave `service_role`.

## 3.6 Validaciones (doble capa)

| Regla | Flutter | Base de datos |
| --- | --- | --- |
| Nombre 1–80, dosis 1–40 | `Validadores` | `CHECK` |
| Pastillas por toma 1–20, existencias 0–9999 | `Validadores.entero` | `CHECK` |
| 1 a 6 horas en formato HH:mm | selector de hora + mensaje | función `horas_validas` |
| Fecha fin ≥ inicio | selector limitado | `CHECK` |
| Tipo y frecuencia de una lista cerrada | menús desplegables | `CHECK ... IN (...)` |
| Cada X horas solo 1, 2, 3, 4, 6, 8, 12 o 24 | menú desplegable | `CHECK` |
| Días de la semana 1-7, cada N días 2-30 | selector y validador | función `dias_validos` y `CHECK` |
| Cantidad por toma > 0, existencias ≥ 0 (decimales) | `Validadores.decimal` | `CHECK` |
| Foto ≤ 2 MB, JPG/PNG | se revisa el tamaño antes de subir | límites del bucket |
