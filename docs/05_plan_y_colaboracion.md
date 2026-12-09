# 5. Plan semanal y colaboración · TomaYa

Cada semana mostramos en clase un avance que se puede probar. Ajusten las fechas a las que indique el docente.

## 5.1 Avances por semana

| Semana | Incremento | Qué mostramos en clase | Ramas |
| --- | --- | --- | --- |
| 1 | Base de la app | Repositorio, README, proyecto que compila, tema y navegación Hoy / Medicamentos / Historial | `feature/tema-navegacion` |
| 2 | Persistencia + cuentas | Supabase con `schema.sql`, registro e inicio de sesión, alta y lista de medicamentos | `feature/auth`, `feature/medicamentos` |
| 3 | Seguridad + foto | RLS probado con 2 cuentas, foto de la caja en bucket privado, validaciones | `feature/rls`, `feature/foto` |
| 4 | Función móvil distintiva | Notificación a la hora con *Tomado* / *Posponer*; agenda de Hoy | `feature/notificaciones`, `feature/hoy` |
| 5 | Integración y pulido | Existencias, historial, estados de carga, vacío, error y sin conexión | `feature/historial` |
| 6 | Versión candidata | Matriz de pruebas llena, APK firmado instalado, presentación ensayada | `release/1.0` |

## 5.2 Responsable

Proyecto individual autorizado por el docente. **Rosado Couoh Adrian Fernando** desarrolla y explica todas las partes:

| Área | Archivos principales |
| --- | --- |
| Autenticación y bienvenida | `login_screen.dart`, `auth_service.dart`, `bienvenida_screen.dart` |
| Interfaz e identidad visual | `app_theme.dart`, `hoy_screen.dart`, `medicamentos_screen.dart`, `medicamento_detalle_screen.dart`, `widgets/` |
| Recordatorios y frecuencias (función móvil) | `notification_service.dart`, `models/medicamento.dart`, `toma_service.dart` |
| Sin conexión | `sin_conexion.dart`, `app_state.dart` |
| Reporte para el médico | `reporte_service.dart`, `historial_screen.dart` |
| Base de datos y seguridad | `supabase/schema.sql`, `medicamento_service.dart` |
| Pruebas | `test/agenda_test.dart`, `docs/04_pruebas.md` |

## 5.3 Reglas de GitHub

1. `main` siempre compila; los cambios entran por Pull Request.
2. Una rama por función: `feature/<nombre>` o `fix/<nombre>`.
3. Commits pequeños en español: `feat: agrega aviso de existencias`, `fix: evita toma duplicada`.
4. Cada Pull Request describe qué cambió y cómo se probó (revisión documentada) antes del merge.
5. Nunca subir `env.json`, `key.properties` ni `.jks`.

## 5.4 Bitácora

| Fecha | Avance | Estado |
| --- | --- | --- |
| 07/11/2026 | Propuesta TomaYa entregada | Hecho |
| 08/12/2026 | Proyecto Flutter + Supabase, autenticación, medicamentos, recordatorios, agenda e historial | Hecho |
| 08/12/2026 | Tipos de medicamento (jarabe, gotas, etc.) y corrección de guardado | Hecho |
| 08/12/2026 | Frecuencias reales y modo sin internet | Hecho |
| 08/12/2026 | Detalle del medicamento y bienvenida con permisos | Hecho |
| 09/12/2026 | Reporte PDF para el médico; repositorio en GitHub | Hecho |
| 09/12/2026 | Prueba de integración con 20 capturas; 4 defectos corregidos; Pull Request unido; APK firmado | Hecho |
| 09/12/2026 | Matriz de pruebas: 17 de 20 con evidencia | Hecho |
| | Entrevistas a usuarios y ensayo de la exposición | Pendiente |
