# 4. Pruebas · TomaYa

## 4.1 Pruebas automáticas

`flutter test` ejecuta `test/agenda_test.dart`: estado de tomas (tomada, pendiente, omitida), tratamientos terminados o pausados, aviso de existencias y validaciones.

Las políticas RLS se probaron con dos usuarios en Postgres: el usuario B ve 0 medicamentos y 0 tomas de A, no puede modificarlos ni borrarlos, y su intento de registrar una toma en un medicamento de A es rechazado por la política.

## 4.2 Matriz de validación (llenar en el teléfono)

| ID | Tipo | Pasos | Resultado esperado | Resultado obtenido | ✔ | Evidencia |
| --- | --- | --- | --- | --- | --- | --- |
| P01 | Instalación | Instalar `app-release.apk` y abrir | Abre en Iniciar sesión, sin cierres | | | captura |
| P02 | Flujo principal | Registrarse → agregar medicamento con hora en 2 min | Aparece en Medicamentos y en Hoy | | | |
| P03 | Función móvil | Cerrar la app y esperar la hora | Llega notificación con nombre y dosis | | | video |
| P04 | Función móvil | Tocar **Tomado** en la notificación | La toma aparece en verde en Hoy | | | |
| P05 | Función móvil | Modo avión y esperar otra hora | La notificación llega igual | | | |
| P06 | Validación | Guardar sin nombre / sin horas / pastillas = 0 | Mensajes claros; no se guarda | | | |
| P07 | Validación | Contraseña de 5 caracteres | "Mínimo 8 caracteres" | | | |
| P08 | Persistencia | Cerrar por completo y volver a abrir | Sesión y datos siguen ahí | | | |
| P09 | Seguridad | Entrar con cuenta B | No ve datos de la cuenta A | | | |
| P10 | Seguridad | Copiar la ruta de una foto de A e intentar abrirla con B | Acceso denegado | | | |
| P11 | Conectividad | Modo avión → tocar **Tomar** | "Sin conexión… No se guardó nada"; sigue pendiente | | | |
| P12 | Duplicados | Tocar Tomar en Hoy y luego Tomado en la notificación | Una sola toma; mensaje "ya estaba registrada" | | | |
| P13 | Existencias | Medicamento con 3 pastillas y 1 por día → tomar | Aviso naranja en Hoy y notificación | | | |
| P14 | Historial | Revisar 7 y 30 días | Porcentajes coinciden con las tomas | | | |
| P15 | Permisos | Negar notificaciones al iniciar | Mensaje que explica cómo activarlas | | | |

## 4.3 Registro de incidencias

| ID | Pasos para reproducir | Esperado | Obtenido | Responsable | Corrección | Nueva prueba |
| --- | --- | --- | --- | --- | --- | --- |
| I01 | | | | | | |
| I02 | | | | | | |

## 4.4 Validación mínima exigida

- **Caso exitoso:** P02–P04.
- **Datos inválidos:** P06.
- **Control de acceso / sin conexión:** P09 y P11.
