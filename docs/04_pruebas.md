# 4. Pruebas · TomaYa

**Entorno de pruebas:** emulador Android 16 (API 36; su reloj está en UTC, por eso la barra muestra 6 horas más que la hora de México) de Android Studio, en Windows. El desarrollador no tiene un teléfono Android, por lo que el APK firmado se instala y se prueba en el emulador, como permiten los lineamientos ("cuando esté justificado, en un entorno Android de prueba").

## 4.1 Pruebas automáticas

`flutter test` ejecuta **17 pruebas** en `test/agenda_test.dart`. Todas pasan:

- Agenda del día: tomada, pendiente, omitida, tratamiento terminado y pausado.
- Existencias: aviso a 3 días, sin control de existencias, jarabe con decimales.
- Frecuencias: cada 8 horas genera 3 tomas, días de la semana, cada 3 días y según necesidad.
- Copia sin conexión: el medicamento y la toma pendiente se guardan y se recuperan igual.
- Reporte PDF: cálculo de cumplimiento y omisiones; el archivo generado es un PDF válido.
- Validaciones de horas y formularios.

**Prueba de integración** (`integration_test/capturas_test.dart`, script `12_capturas_automaticas`): recorre la app en el emulador como lo haría una persona (inicio de sesión, bienvenida, formulario con errores, 3 medicamentos de distintos tipos y frecuencias, tomas, detalle, Compré más, historial y cambio de cuenta) y guarda 20 capturas en `docs/evidencias`. Resultado final: **All tests passed** (09/12/2026). Durante su desarrollo encontró 4 defectos reales (I06 a I09), ya corregidos.

Seguridad de la base de datos: las políticas RLS se probaron con dos usuarios en PostgreSQL. El usuario B ve 0 medicamentos y 0 tomas de A, no puede modificarlos ni borrarlos, y su intento de registrar una toma en un medicamento de A es rechazado. Las reglas `CHECK` rechazan tipos, frecuencias, días e intervalos inválidos.

## 4.2 Matriz de validación

Evidencia: captura en `docs/evidencias/<ID>.png`, tomada con el script de capturas.

| ID | Tipo | Pasos | Resultado esperado | Resultado obtenido | ✔ y evidencia |
| --- | --- | --- | --- | --- | --- |
| P01 | Instalación | Instalar `TomaYa.apk` firmado y abrir | Abre en Iniciar sesión, sin cierres | `entrega/TomaYa.apk` firmado (62 MB, 09/12/2026): `adb install` → Success; abre en Iniciar sesión, sin cierres | ✔ `P01_inicio_sesion.png` |
| P02 | Flujo principal | Registrarse y recorrer la bienvenida | Explica y pide notificaciones; entra a Hoy | Bienvenida de 3 pasos y entrada a Hoy | ✔ `P02a`, `P20`, `P02b`, `P02c` |
| P03 | Flujo principal | Agregar cápsula *cada 8 horas* desde una hora cercana, con foto | Se generan 3 horas; aparece en Medicamentos y Hoy | Se generan 00:00, 08:00 y 16:00; aparece en la lista y en Hoy | ✔ `P03a_formulario_cada_8_horas.png`, `P03b_lista_medicamentos.png` |
| P04 | Flujo principal | Agregar jarabe 5 ml, 120 ml en existencia | Se guarda con unidad ml y decimales | Jarabe 7.5 ml, 120 ml, cada 12 h (08:00 y 20:00) | ✔ `P04a_formulario_jarabe.png` |
| P05 | Función móvil | Cerrar la app y esperar la hora | Llega la notificación con nombre y dosis | Llegó "Hora de tu medicamento · IBUPROFENO 500 mg · 3 pza · 11:50" con la app cerrada, con botones Tomado y Posponer 10 min | ✔ `P05.png` |
| P06 | Función móvil | Tocar **Tomado** en la notificación (y **Tomar** en Hoy) | La toma aparece en verde en Hoy | Desde la notificación y desde Hoy: la toma de las 11:50 queda "Tomada" | ✔ `P06.png`, `P06_toma_registrada.png` |
| P07 | Validación | Guardar sin nombre / sin horas / cantidad 0 | Mensajes claros; no se guarda | Mensajes en rojo en inicio de sesión y formulario; no se guarda | ✔ `P07a_validacion_login.png`, `P07b_validacion_formulario.png` |
| P08 | Persistencia | Cerrar por completo y volver a abrir | Sesión y datos siguen ahí | Tras cerrar y abrir, Hoy conserva tomas, avisos y sesión | ✔ `P08.png` |
| P09 | Seguridad | Entrar con una segunda cuenta | No ve datos de la primera | La cuenta B (adriancouoh672+prueba) ve la lista vacía | ✔ `P09_cuenta_b_sin_datos_de_a.png` |
| P10 | Seguridad | Volver a la primera cuenta | Sus datos siguen intactos | Al volver, la cuenta A conserva sus medicamentos | ✔ `P10_cuenta_a_datos_intactos.png` |
| P11 | Conectividad | Modo avión → tocar **Tomar** | Queda *Por sincronizar*, sin confirmación falsa | Con modo avión la toma queda "Tomada · Por sincronizar", sin confirmación falsa | ✔ `P11.png` |
| P12 | Conectividad | Quitar el modo avión | Se envía sola y avisa "Se envió 1 toma…" | | |
| P13 | Duplicados | Tomar en Hoy y luego **Tomado** en la notificación | Una sola toma; "ya estaba registrada" | | |
| P14 | Existencias | Medicamento con existencias para ≤ 3 días → tomar | Aviso naranja en Hoy y notificación | Aviso naranja: "Amoxicilina: quedan 6 cáps (2 día(s))" | ✔ `P14_hoy_agenda_y_aviso.png` |
| P15 | Existencias | Detalle → **Compré más** → 30 | Existencias aumentan 30 | Diálogo "Ya compré más" y mensaje "Listo: ahora tienes … ml" | ✔ `P15a`, `P15b`, `P15c` |
| P16 | Frecuencias | Medicamento *Lun, Mié, Vie* | Solo aparece en Hoy esos días | | |
| P17 | Según necesidad | Paracetamol "según necesidad" → **Tomé una** | Se registra con la hora actual | Sección Según necesidad; "Listo: Paracetamol de las 17:34 registrada" | ✔ `P17_segun_necesidad.png` |
| P18 | Historial | Revisar 7 y 30 días | Porcentajes coinciden con las tomas | Historial de 7 y 30 días con porcentajes y botón de reporte | ✔ `P18a`, `P18b` |
| P19 | Reporte | Historial → **Reporte para el médico** | Se genera el PDF y se abre el menú de compartir | Se generó `TomaYa_reporte_2026-12-03_a_2026-12-09.pdf` y se abrió el menú de compartir (Drive, Messages, Bluetooth…) | ✔ `P19.png` |
| P20 | Permisos | Negar notificaciones en la bienvenida | Explica cómo activarlas después | La bienvenida explica para qué sirven las notificaciones antes de pedirlas | ✔ `P20_bienvenida_permisos.png` |

## 4.3 Registro de incidencias

| ID | Pasos para reproducir | Esperado | Obtenido | Corrección aplicada | Nueva prueba |
| --- | --- | --- | --- | --- | --- |
| I01 | Agregar un medicamento y tocar Guardar | Aparece en Medicamentos y en Hoy | No aparecía: el formulario esperaba a que se programaran los recordatorios; si eso fallaba, no se cerraba ni se actualizaban las listas | Guardar primero, cerrar y refrescar las listas; los recordatorios se programan después sin bloquear; mensajes de error con el detalle; las listas se recargan al cambiar de pestaña | P03 y P04 ✔ |
| I02 | Agregar un jarabe o gotas | Poder elegir el tipo y la unidad | Solo aceptaba pastillas enteras | Tipos de medicamento, unidad editable, cantidades con decimales, existencias opcionales, concentración opcional (migración 02) | P04 ✔ |
| I03 | Antibiótico cada 8 horas | Calcular las horas solo | Solo había horas fijas diarias | Frecuencias: cada X horas, días de la semana, cada N días, según necesidad (migración 03) | P03, P16 y P17 ✔ |
| I04 | Tocar Tomar sin internet | Guardar la toma y enviarla después | Solo mostraba error | Cola de tomas sin conexión y copia local de datos | P11 y P12 ✔ |
| I05 | Ejecutar la app en el emulador | El emulador responde | El emulador quedó "offline" (entorno, no la app) | Reinicio en frío del emulador sin snapshot y con más memoria (script 6) | P01 ✔ |
| I06 | Abrir la bienvenida, el formulario o el detalle desde la pantalla principal | La pantalla se abre sin errores | La prueba automática detectó "multiple heroes share the same tag": los botones flotantes de Medicamentos e Historial usaban la misma etiqueta de animación | Etiqueta única (`heroTag`) en cada botón flotante | Prueba de integración ✔ |
| I07 | Cambiar de pestaña o volver de otra pantalla | Las listas se recargan sin errores | La prueba automática detectó "setState() callback argument returned a Future" en Hoy, Medicamentos e Historial | La recarga asigna el `Future` dentro de un bloque `{ }` en lugar de devolverlo desde `setState` | Prueba de integración ✔ |
| I08 | Cerrar sesión y entrar con otra cuenta mientras Android muestra el aviso de permiso de notificaciones | La app sigue funcionando | La prueba automática detectó `PlatformException(permissionRequestInProgress)` sin manejar | `pedirPermiso()` atrapa la excepción y no repite la solicitud | Prueba de integración ✔ |
| I09 | Detalle › Compré más › escribir 60 › Sumar | Las existencias se actualizan | Pantalla roja: `_dependents.isEmpty` (el campo del diálogo se liberaba mientras aún se animaba el cierre) | El controlador del campo se libera después de la animación | Prueba de integración ✔ (`P15c`) |

## 4.4 Validación mínima exigida

- **Caso exitoso:** P03, P05 y P06.
- **Datos inválidos:** P07.
- **Control de acceso y error de conexión:** P09, P11 y P12.
